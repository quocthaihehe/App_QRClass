package vn.qrclass;

import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

/** Kết nối cơ sở dữ liệu SQLite, tạo bảng và thêm dữ liệu mẫu. */
final class Database {
    /** Thư mục chứa dữ liệu. Mặc định là "data", có thể đổi khi chạy thử. */
    static final Path FOLDER = Path.of(System.getProperty("qrclass.dataDir",
        System.getenv().getOrDefault("QRCLASS_DATA_DIR", "data")));

    /** Địa chỉ file cơ sở dữ liệu. */
    private static final String URL = "jdbc:sqlite:" + FOLDER.resolve("qrclass.db");

    private Database() {}

    /** Mở một kết nối. Luôn gọi trong try (...) để kết nối tự đóng khi xong việc. */
    static Connection open() throws SQLException {
        Connection db = DriverManager.getConnection(URL);
        try (Statement s = db.createStatement()) {
            s.execute("PRAGMA foreign_keys=ON");     // bật kiểm tra khóa ngoại
            s.execute("PRAGMA busy_timeout=5000");   // file đang bận thì chờ tối đa 5 giây
        }
        return db;
    }

    /** Chạy câu lệnh thêm, sửa hoặc xóa. Trả về số dòng bị thay đổi. */
    static int update(Connection db, String sql, Object... values) throws SQLException {
        try (PreparedStatement p = db.prepareStatement(sql)) {
            // Gắn từng giá trị vào dấu ? tương ứng. Cách này tránh lỗi SQL injection.
            for (int i = 0; i < values.length; i++) p.setObject(i + 1, values[i]);
            return p.executeUpdate();
        }
    }

    /** Kiểm tra câu SELECT có trả về dòng nào không. */
    static boolean exists(Connection db, String sql, Object... values) throws SQLException {
        try (PreparedStatement p = db.prepareStatement(sql)) {
            for (int i = 0; i < values.length; i++) p.setObject(i + 1, values[i]);
            try (ResultSet rows = p.executeQuery()) {
                return rows.next();   // true nếu có ít nhất một dòng
            }
        }
    }

    /** Báo lỗi 403 nếu người dùng không đúng vai trò ("student" hoặc "lecturer"). */
    static void requireRole(Connection db, String userId, String role, String message) throws SQLException {
        if (!exists(db, "SELECT 1 FROM users WHERE id=? AND role=?", userId, role)) {
            throw new ApiException(403, message);
        }
    }

    /** Tạo thư mục, tạo các bảng còn thiếu và thêm tài khoản mẫu. Chạy mỗi lần mở máy chủ. */
    static void prepare() throws Exception {
        Files.createDirectories(FOLDER);
        try (Connection db = open()) {
            createTables(db);
            addMissingColumns(db);
            addSampleUsers(db);
        }
    }

    private static void createTables(Connection db) throws SQLException {
        // Người dùng: sinh viên và giảng viên
        update(db, """
            CREATE TABLE IF NOT EXISTS users(
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                email TEXT UNIQUE NOT NULL,
                role TEXT NOT NULL,
                student_code TEXT)""");
        // Buổi học. is_open = 1 nghĩa là giảng viên đang mở điểm danh
        update(db, """
            CREATE TABLE IF NOT EXISTS sessions(
                id TEXT PRIMARY KEY,
                lecturer_id TEXT NOT NULL REFERENCES users(id),
                course_name TEXT NOT NULL,
                starts_at TEXT NOT NULL,
                ends_at TEXT NOT NULL,
                is_open INTEGER NOT NULL DEFAULT 0)""");
        // Điểm danh. UNIQUE: mỗi sinh viên chỉ có một dòng cho mỗi buổi
        update(db, """
            CREATE TABLE IF NOT EXISTS attendance(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL REFERENCES sessions(id),
                student_id TEXT NOT NULL REFERENCES users(id),
                checked_at TEXT NOT NULL,
                method TEXT NOT NULL,
                UNIQUE(session_id, student_id))""");
        // Đặc trưng khuôn mặt (đã mã hóa), không lưu ảnh
        update(db, """
            CREATE TABLE IF NOT EXISTS faces(
                student_id TEXT PRIMARY KEY REFERENCES users(id),
                embedding BLOB NOT NULL,
                model TEXT NOT NULL,
                updated_at TEXT NOT NULL)""");
        // Yêu cầu đổi khuôn mặt đang chờ giảng viên duyệt
        update(db, """
            CREATE TABLE IF NOT EXISTS face_change_requests(
                student_id TEXT PRIMARY KEY REFERENCES users(id),
                requested_at TEXT NOT NULL)""");
        // Đơn xin nghỉ. status: pending (chờ), approved (duyệt), rejected (từ chối)
        update(db, """
            CREATE TABLE IF NOT EXISTS leaves(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                student_id TEXT NOT NULL REFERENCES users(id),
                session_id TEXT NOT NULL REFERENCES sessions(id),
                submitted_name TEXT NOT NULL,
                reason TEXT NOT NULL,
                status TEXT NOT NULL DEFAULT 'pending',
                created_at TEXT NOT NULL,
                note TEXT,
                reviewed_at TEXT)""");
        // Ảnh minh chứng của đơn nghỉ
        update(db, """
            CREATE TABLE IF NOT EXISTS leave_attachments(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                leave_id INTEGER NOT NULL REFERENCES leaves(id) ON DELETE CASCADE,
                content_type TEXT NOT NULL,
                bytes BLOB NOT NULL)""");
    }

    /** Cơ sở dữ liệu tạo từ bản cũ chưa có hai cột này, nên thêm vào mà không mất dữ liệu. */
    private static void addMissingColumns(Connection db) throws SQLException {
        for (String column : new String[] {"note", "reviewed_at"}) {
            boolean found = exists(db, "SELECT 1 FROM pragma_table_info('leaves') WHERE name=?", column);
            if (!found) update(db, "ALTER TABLE leaves ADD COLUMN " + column + " TEXT");
        }
    }

    /** Thêm tài khoản mẫu. Danh sách này phải khớp với lib/data/mock/mock_seed.dart của app. */
    private static void addSampleUsers(Connection db) throws SQLException {
        addUser(db, "gv1", "Nguyễn Văn An", "gv@qrclass.app", "lecturer", "GV0123");
        addUser(db, "gv2", "Trần Minh Khoa", "gv2@qrclass.app", "lecturer", "GV0124");
        addUser(db, "gv3", "Lê Thu Hà", "gv3@qrclass.app", "lecturer", "GV0125");
        addUser(db, "sv1", "Nguyễn Quốc Thái", "sv@qrclass.app", "student", "2280601234");
        // Các bạn cùng lớp: sv2, sv3, ... có mã sinh viên tăng dần từ 2280601301
        String[] classmates = {"Trần Minh Anh", "Lê Hoàng Phúc", "Phạm Gia Hân", "Võ Thanh Tùng",
            "Đặng Khánh Linh", "Bùi Anh Khoa", "Ngô Thùy Dương", "Huỳnh Đức Trí",
            "Phan Bảo Ngọc", "Đỗ Minh Quân", "Lý Tuấn Kiệt"};
        for (int i = 0; i < classmates.length; i++) {
            String id = "sv" + (i + 2);
            addUser(db, id, classmates[i], id + "@qrclass.app", "student", "" + (2280601301L + i));
        }
    }

    private static void addUser(Connection db, String id, String name, String email, String role, String code)
            throws SQLException {
        // OR IGNORE: tài khoản đã có thì bỏ qua, không báo lỗi
        update(db, "INSERT OR IGNORE INTO users VALUES(?,?,?,?,?)", id, name, email, role, code);
    }
}
