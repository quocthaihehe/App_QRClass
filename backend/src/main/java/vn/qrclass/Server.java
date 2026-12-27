package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import javax.crypto.Cipher;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.sql.*;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

public final class Server {
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final Map<String, String> TOKENS = new ConcurrentHashMap<>();
    private static final Path DATA = Path.of("data");
    private static final String DB = "jdbc:sqlite:" + DATA.resolve("qrclass.db");
    private static SecretKey key;
    private static final byte[] qrSecret = new byte[32];

    public static void main(String[] args) throws Exception {
        Files.createDirectories(DATA);
        key = loadKey();
        RANDOM.nextBytes(qrSecret);
        initDb();
        int port = Integer.parseInt(System.getenv().getOrDefault("PORT", "8080"));
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", port), 0);
        server.createContext("/api/", Server::handle);
        server.setExecutor(java.util.concurrent.Executors.newCachedThreadPool());
        server.start();
        Files.writeString(DATA.resolve("server.port"), Integer.toString(port));
        System.out.println("QRClass demo backend: http://127.0.0.1:" + port);
    }

    private static SecretKey loadKey() throws Exception {
        Path file = DATA.resolve("face.key");
        byte[] bytes;
        if (Files.exists(file)) bytes = Base64.getDecoder().decode(Files.readString(file));
        else {
            bytes = new byte[32];
            RANDOM.nextBytes(bytes);
            Files.writeString(file, Base64.getEncoder().encodeToString(bytes));
        }
        return new SecretKeySpec(bytes, "AES");
    }

    private static Connection db() throws SQLException {
        Connection c = DriverManager.getConnection(DB);
        try (Statement s = c.createStatement()) {
            s.execute("PRAGMA foreign_keys=ON");
            s.execute("PRAGMA busy_timeout=5000");
        }
        return c;
    }

    private static void initDb() throws SQLException {
        try (Connection c = db(); Statement s = c.createStatement()) {
            s.executeUpdate("CREATE TABLE IF NOT EXISTS users(id TEXT PRIMARY KEY, name TEXT NOT NULL, email TEXT UNIQUE NOT NULL, role TEXT NOT NULL, student_code TEXT)");
            s.executeUpdate("CREATE TABLE IF NOT EXISTS sessions(id TEXT PRIMARY KEY, lecturer_id TEXT NOT NULL, course_name TEXT NOT NULL, starts_at TEXT NOT NULL, ends_at TEXT NOT NULL, is_open INTEGER NOT NULL DEFAULT 0, FOREIGN KEY(lecturer_id) REFERENCES users(id))");
            s.executeUpdate("CREATE TABLE IF NOT EXISTS attendance(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id TEXT NOT NULL, student_id TEXT NOT NULL, checked_at TEXT NOT NULL, method TEXT NOT NULL, UNIQUE(session_id,student_id), FOREIGN KEY(session_id) REFERENCES sessions(id), FOREIGN KEY(student_id) REFERENCES users(id))");
            s.executeUpdate("CREATE TABLE IF NOT EXISTS faces(student_id TEXT PRIMARY KEY, embedding BLOB NOT NULL, model TEXT NOT NULL, updated_at TEXT NOT NULL, FOREIGN KEY(student_id) REFERENCES users(id))");
            s.executeUpdate("CREATE TABLE IF NOT EXISTS leaves(id INTEGER PRIMARY KEY AUTOINCREMENT, student_id TEXT NOT NULL, session_id TEXT NOT NULL, submitted_name TEXT NOT NULL, reason TEXT NOT NULL, status TEXT NOT NULL DEFAULT 'pending', created_at TEXT NOT NULL, FOREIGN KEY(student_id) REFERENCES users(id), FOREIGN KEY(session_id) REFERENCES sessions(id))");
            s.executeUpdate("INSERT OR IGNORE INTO users VALUES('sv1','Nguyễn Quốc Thái','sv@qrclass.app','student','2280601234')");
            s.executeUpdate("INSERT OR IGNORE INTO users VALUES('gv1','Nguyễn Văn An','gv@qrclass.app','lecturer','GV0123')");
            // Giảng viên và sinh viên còn lại trong dữ liệu mẫu của app (lib/data/mock/mock_seed.dart).
            s.executeUpdate("INSERT OR IGNORE INTO users VALUES('gv2','Trần Minh Khoa','gv2@qrclass.app','lecturer','GV0124'),('gv3','Lê Thu Hà','gv3@qrclass.app','lecturer','GV0125')");
            s.executeUpdate("INSERT OR IGNORE INTO users VALUES" +
                "('sv2','Trần Minh Anh','sv2@qrclass.app','student','2280601301'),('sv3','Lê Hoàng Phúc','sv3@qrclass.app','student','2280601302'),('sv4','Phạm Gia Hân','sv4@qrclass.app','student','2280601303')," +
                "('sv5','Võ Thanh Tùng','sv5@qrclass.app','student','2280601304'),('sv6','Đặng Khánh Linh','sv6@qrclass.app','student','2280601305'),('sv7','Bùi Anh Khoa','sv7@qrclass.app','student','2280601306')," +
                "('sv8','Ngô Thùy Dương','sv8@qrclass.app','student','2280601307'),('sv9','Huỳnh Đức Trí','sv9@qrclass.app','student','2280601308'),('sv10','Phan Bảo Ngọc','sv10@qrclass.app','student','2280601309')," +
                "('sv11','Đỗ Minh Quân','sv11@qrclass.app','student','2280601310'),('sv12','Lý Tuấn Kiệt','sv12@qrclass.app','student','2280601311')");
        }
    }

    private static void handle(HttpExchange x) throws IOException {
        try {
            String path = x.getRequestURI().getPath();
            String method = x.getRequestMethod();
            if (path.equals("/api/health") && method.equals("GET")) { reply(x, 200, Map.of("ok", true)); return; }
            if (path.equals("/api/login") && method.equals("POST")) { login(x); return; }
            String user = authenticate(x);
            if (user == null) { reply(x, 401, Map.of("error", "Chưa đăng nhập")); return; }
            if (path.equals("/api/sessions/open") && method.equals("POST")) { openSession(x, user); return; }
            if (path.startsWith("/api/sessions/") && path.endsWith("/state") && method.equals("GET")) {
                sessionState(x, path.substring(14, path.length() - 6)); return;
            }
            if (path.startsWith("/api/sessions/") && path.endsWith("/attendance") && method.equals("GET")) {
                sessionAttendance(x, user, path.substring(14, path.length() - 11)); return;
            }
            if (path.startsWith("/api/sessions/") && path.endsWith("/attendance") && method.equals("POST")) {
                markAttendance(x, user, path.substring(14, path.length() - 11)); return;
            }
            if (path.startsWith("/api/sessions/") && path.endsWith("/qr") && method.equals("GET")) {
                issueQr(x, user, path.substring(14, path.length() - 3)); return;
            }
            if (path.equals("/api/faces/me") && method.equals("GET")) { faceState(x, user); return; }
            if (path.equals("/api/faces/me") && method.equals("PUT")) { registerFace(x, user); return; }
            if (path.equals("/api/faces/me") && method.equals("DELETE")) { deleteFace(x, user); return; }
            if (path.equals("/api/attendance") && method.equals("POST")) { checkIn(x, user); return; }
            if (path.equals("/api/attendance") && method.equals("GET")) { listAttendance(x, user); return; }
            if (path.equals("/api/leaves") && method.equals("POST")) { createLeave(x, user); return; }
            if (path.equals("/api/leaves") && method.equals("GET")) { listLeaves(x, user); return; }
            if (path.equals("/api/leaves/review") && method.equals("POST")) { reviewLeave(x, user); return; }
            reply(x, 404, Map.of("error", "Không tìm thấy API"));
        } catch (IllegalArgumentException e) {
            reply(x, 400, Map.of("error", e.getMessage()));
        } catch (Exception e) {
            e.printStackTrace();
            reply(x, 500, Map.of("error", "Lỗi máy chủ"));
        } finally {
            x.close();
        }
    }

    private static JsonNode body(HttpExchange x) throws IOException {
        byte[] bytes = x.getRequestBody().readNBytes(64 * 1024 + 1);
        if (bytes.length > 64 * 1024) throw new IllegalArgumentException("Dữ liệu quá lớn");
        return JSON.readTree(bytes);
    }
    private static String required(JsonNode n, String field) {
        String value = n.path(field).asText("").trim();
        if (value.isEmpty()) throw new IllegalArgumentException("Thiếu " + field);
        return value;
    }
    private static void reply(HttpExchange x, int status, Object value) throws IOException {
        byte[] bytes = JSON.writeValueAsBytes(value);
        x.getResponseHeaders().set("Content-Type", "application/json; charset=utf-8");
        x.getResponseHeaders().set("Cache-Control", "no-store");
        x.sendResponseHeaders(status, bytes.length);
        x.getResponseBody().write(bytes);
    }
    private static String authenticate(HttpExchange x) {
        String h = x.getRequestHeaders().getFirst("Authorization");
        return h != null && h.startsWith("Bearer ") ? TOKENS.get(h.substring(7)) : null;
    }
    private static String role(Connection c, String user) throws SQLException {
        try (PreparedStatement p = c.prepareStatement("SELECT role FROM users WHERE id=?")) {
            p.setString(1, user);
            try (ResultSet r = p.executeQuery()) { return r.next() ? r.getString(1) : ""; }
        }
    }
    private static void login(HttpExchange x) throws Exception {
        JsonNode n = body(x);
        String email = required(n, "email").toLowerCase(Locale.ROOT);
        String password = required(n, "password");
        if (!password.equals("123456")) { reply(x, 401, Map.of("error", "Thông tin đăng nhập sai")); return; }
        try (Connection c = db(); PreparedStatement p = c.prepareStatement("SELECT id FROM users WHERE email=?")) {
            p.setString(1, email);
            try (ResultSet r = p.executeQuery()) {
                if (!r.next()) { reply(x, 401, Map.of("error", "Thông tin đăng nhập sai")); return; }
                byte[] bytes = new byte[32]; RANDOM.nextBytes(bytes);
                String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
                TOKENS.put(token, r.getString(1));
                reply(x, 200, Map.of("token", token));
            }
        }
    }
    private static void openSession(HttpExchange x, String user) throws Exception {
        JsonNode n = body(x);
        try (Connection c = db()) {
            if (!role(c, user).equals("lecturer")) { reply(x, 403, Map.of("error", "Chỉ giảng viên được mở điểm danh")); return; }
            String id = required(n, "sessionId");
            String course = required(n, "courseName");
            Instant start = Instant.parse(required(n, "startsAt"));
            Instant end = Instant.parse(required(n, "endsAt"));
            if (!end.isAfter(start)) throw new IllegalArgumentException("Thời gian buổi học không hợp lệ");
            try (PreparedStatement p = c.prepareStatement("INSERT INTO sessions(id,lecturer_id,course_name,starts_at,ends_at,is_open) VALUES(?,?,?,?,?,?) ON CONFLICT(id) DO UPDATE SET is_open=excluded.is_open WHERE lecturer_id=excluded.lecturer_id")) {
                p.setString(1,id); p.setString(2,user); p.setString(3,course);
                p.setString(4,start.toString()); p.setString(5,end.toString());
                p.setInt(6,n.path("open").asBoolean() ? 1 : 0);
                if (p.executeUpdate() == 0) { reply(x,403,Map.of("error","Buổi học thuộc giảng viên khác")); return; }
            }
            reply(x, 200, Map.of("ok", true));
        }
    }
    private static String sign(String session, long slot) throws Exception {
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(qrSecret, "HmacSHA256"));
        byte[] digest = mac.doFinal((session + ":" + slot).getBytes(StandardCharsets.UTF_8));
        return HexFormat.of().formatHex(digest, 0, 12);
    }
    private static void sessionState(HttpExchange x, String session) throws Exception {
        try(Connection c=db();PreparedStatement p=c.prepareStatement("SELECT is_open FROM sessions WHERE id=?")) {
            p.setString(1,session);
            try(ResultSet r=p.executeQuery()) { reply(x,200,Map.of("open",r.next() && r.getInt(1)==1)); }
        }
    }
    private static void sessionAttendance(HttpExchange x,String user,String session) throws Exception {
        List<Map<String,Object>> rows=new ArrayList<>();
        try(Connection c=db();PreparedStatement owner=c.prepareStatement("SELECT lecturer_id FROM sessions WHERE id=?")) {
            owner.setString(1,session);
            try(ResultSet r=owner.executeQuery()) {
                if(!r.next()) {reply(x,200,rows);return;}
                if(!r.getString(1).equals(user)) {reply(x,403,Map.of("error","Không có quyền xem"));return;}
            }
            try(PreparedStatement p=c.prepareStatement("SELECT student_id,checked_at,method FROM attendance WHERE session_id=?")) {
                p.setString(1,session);
                try(ResultSet r=p.executeQuery()) {
                    while(r.next()) rows.add(Map.of("studentId",r.getString(1),"checkedAt",r.getString(2),"method",r.getString(3)));
                }
            }
        }
        reply(x,200,rows);
    }
    /** Giảng viên sửa tay: thêm hoặc bỏ một sinh viên trong danh sách của buổi mình dạy. */
    private static void markAttendance(HttpExchange x, String user, String session) throws Exception {
        JsonNode n = body(x);
        String student = required(n, "studentId");
        if (!n.path("present").isBoolean()) throw new IllegalArgumentException("Thiếu present");
        try (Connection c = db()) {
            if (!role(c, user).equals("lecturer")) { reply(x, 403, Map.of("error", "Chỉ giảng viên được sửa điểm danh")); return; }
            if (!role(c, student).equals("student")) { reply(x, 404, Map.of("error", "Không tìm thấy sinh viên")); return; }
            // Buổi học có thể chưa từng mở QR nên chưa có trong DB; tạo ở trạng thái đóng.
            try (PreparedStatement p = c.prepareStatement("INSERT OR IGNORE INTO sessions(id,lecturer_id,course_name,starts_at,ends_at,is_open) VALUES(?,?,?,?,?,0)")) {
                p.setString(1, session); p.setString(2, user); p.setString(3, required(n, "courseName"));
                p.setString(4, Instant.parse(required(n, "startsAt")).toString());
                p.setString(5, Instant.parse(required(n, "endsAt")).toString());
                p.executeUpdate();
            }
            try (PreparedStatement p = c.prepareStatement("SELECT 1 FROM sessions WHERE id=? AND lecturer_id=?")) {
                p.setString(1, session); p.setString(2, user);
                try (ResultSet r = p.executeQuery()) {
                    if (!r.next()) { reply(x, 403, Map.of("error", "Buổi học thuộc giảng viên khác")); return; }
                }
            }
            if (n.path("present").asBoolean()) {
                String method = n.path("simulated").asBoolean() ? "simulated" : "manual";
                try (PreparedStatement p = c.prepareStatement("INSERT INTO attendance(session_id,student_id,checked_at,method) VALUES(?,?,?,?) ON CONFLICT(session_id,student_id) DO NOTHING")) {
                    p.setString(1, session); p.setString(2, student);
                    p.setString(3, Instant.now().toString()); p.setString(4, method);
                    p.executeUpdate();
                }
            } else {
                try (PreparedStatement p = c.prepareStatement("DELETE FROM attendance WHERE session_id=? AND student_id=?")) {
                    p.setString(1, session); p.setString(2, student); p.executeUpdate();
                }
            }
            reply(x, 200, Map.of("ok", true));
        }
    }
    private static void issueQr(HttpExchange x, String user, String session) throws Exception {
        try (Connection c = db(); PreparedStatement p = c.prepareStatement("SELECT lecturer_id,is_open FROM sessions WHERE id=?")) {
            p.setString(1,session);
            try (ResultSet r = p.executeQuery()) {
                if (!r.next() || !r.getString(1).equals(user) || r.getInt(2) != 1) { reply(x,403,Map.of("error","Phiên chưa mở")); return; }
            }
        }
        long slot = Instant.now().getEpochSecond()/60;
        reply(x,200,Map.of("token","QRC2|"+session+"|"+slot+"|"+sign(session,slot),"expiresAt",(slot+1)*60));
    }
    private static boolean validQr(String token, String session) throws Exception {
        String[] parts = token.split("\\|");
        if (parts.length != 4 || !parts[0].equals("QRC2") || !parts[1].equals(session)) return false;
        long slot;
        try { slot = Long.parseLong(parts[2]); } catch (NumberFormatException e) { return false; }
        long now = Instant.now().getEpochSecond();
        long current = now/60;
        if (!(slot == current || (slot == current-1 && now%60<5))) return false;
        return MessageDigest.isEqual(parts[3].getBytes(StandardCharsets.US_ASCII),sign(session,slot).getBytes(StandardCharsets.US_ASCII));
    }
    private static byte[] encrypt(double[] values) throws Exception {
        byte[] iv = new byte[12]; RANDOM.nextBytes(iv);
        ByteBuffer data = ByteBuffer.allocate(values.length * 8);
        for (double v : values) data.putDouble(v);
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE,key,new GCMParameterSpec(128,iv));
        byte[] encrypted = cipher.doFinal(data.array());
        return ByteBuffer.allocate(iv.length+encrypted.length).put(iv).put(encrypted).array();
    }
    private static double[] decrypt(byte[] bytes) throws Exception {
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE,key,new GCMParameterSpec(128,Arrays.copyOf(bytes,12)));
        ByteBuffer data = ByteBuffer.wrap(cipher.doFinal(bytes,12,bytes.length-12));
        double[] out = new double[data.remaining()/8];
        for (int i=0;i<out.length;i++) out[i]=data.getDouble();
        return out;
    }
    private static double[] embedding(JsonNode n) {
        JsonNode a = n.path("embedding");
        if (!a.isArray() || a.size()!=256) throw new IllegalArgumentException("Embedding phải có 256 giá trị");
        double[] out = new double[256]; double norm=0;
        for(int i=0;i<256;i++) {
            out[i]=a.get(i).asDouble(Double.NaN);
            if (!Double.isFinite(out[i])) throw new IllegalArgumentException("Embedding không hợp lệ");
            norm+=out[i]*out[i];
        }
        if (norm<0.5 || norm>1.5) throw new IllegalArgumentException("Embedding chưa chuẩn hóa");
        return out;
    }
    private static void faceState(HttpExchange x, String user) throws Exception {
        try(Connection c=db(); PreparedStatement p=c.prepareStatement("SELECT 1 FROM faces WHERE student_id=?")) {
            p.setString(1,user);
            try(ResultSet r=p.executeQuery()) { reply(x,200,Map.of("registered",r.next())); }
        }
    }
    private static void registerFace(HttpExchange x, String user) throws Exception {
        JsonNode n=body(x); double[] vector=embedding(n);
        try(Connection c=db()) {
            if(!role(c,user).equals("student")) { reply(x,403,Map.of("error","Chỉ sinh viên đăng ký khuôn mặt")); return; }
            try(PreparedStatement p=c.prepareStatement("INSERT INTO faces VALUES(?,?,?,?) ON CONFLICT(student_id) DO UPDATE SET embedding=excluded.embedding,model=excluded.model,updated_at=excluded.updated_at")) {
                p.setString(1,user); p.setBytes(2,encrypt(vector)); p.setString(3,"intel0095-v7"); p.setString(4,Instant.now().toString()); p.executeUpdate();
            }
            reply(x,200,Map.of("registered",true));
        }
    }
    private static void deleteFace(HttpExchange x, String user) throws Exception {
        try(Connection c=db();PreparedStatement p=c.prepareStatement("DELETE FROM faces WHERE student_id=?")) {
            p.setString(1,user);p.executeUpdate();reply(x,200,Map.of("registered",false));
        }
    }
    private static double similarity(double[] a,double[] b) {
        double dot=0,na=0,nb=0;
        for(int i=0;i<a.length;i++){dot+=a[i]*b[i];na+=a[i]*a[i];nb+=b[i]*b[i];}
        return dot/Math.sqrt(na*nb);
    }
    private static void checkIn(HttpExchange x, String user) throws Exception {
        JsonNode n=body(x); String token=required(n,"token"); String[] parts=token.split("\\|");
        if(parts.length!=4){reply(x,400,Map.of("error","QR không hợp lệ"));return;}
        String session=parts[1];
        try(Connection c=db()) {
            if(!role(c,user).equals("student")){reply(x,403,Map.of("error","Chỉ sinh viên được điểm danh"));return;}
            try(PreparedStatement p=c.prepareStatement("SELECT starts_at,ends_at,is_open FROM sessions WHERE id=?")) {
                p.setString(1,session);
                try(ResultSet r=p.executeQuery()){
                    if(!r.next() || r.getInt(3)!=1){reply(x,400,Map.of("error","Phiên chưa mở"));return;}
                    Instant now=Instant.now();
                    if(now.isBefore(Instant.parse(r.getString(1))) || !now.isBefore(Instant.parse(r.getString(2)))){reply(x,400,Map.of("error","Ngoài thời gian buổi học"));return;}
                }
            }
            if(!validQr(token,session)){reply(x,400,Map.of("error","QR hết hạn hoặc không hợp lệ"));return;}
            String method="qr";
            try(PreparedStatement p=c.prepareStatement("SELECT embedding FROM faces WHERE student_id=?")) {
                p.setString(1,user);
                try(ResultSet r=p.executeQuery()){
                    if(r.next()){
                        if(!n.path("embedding").isArray()){reply(x,400,Map.of("error","Cần xác minh khuôn mặt"));return;}
                        if(similarity(decrypt(r.getBytes(1)),embedding(n))<0.34){reply(x,403,Map.of("error","Khuôn mặt không khớp"));return;}
                        method="qr_face";
                    }
                }
            }
            try(PreparedStatement p=c.prepareStatement("INSERT INTO attendance(session_id,student_id,checked_at,method) VALUES(?,?,?,?)")) {
                p.setString(1,session);p.setString(2,user);p.setString(3,Instant.now().toString());p.setString(4,method);p.executeUpdate();
            } catch(SQLException e) {reply(x,409,Map.of("error","Đã điểm danh buổi này"));return;}
            reply(x,200,Map.of("ok",true,"method",method));
        }
    }
    private static void listAttendance(HttpExchange x,String user) throws Exception {
        List<Map<String,Object>> rows=new ArrayList<>();
        try(Connection c=db();PreparedStatement p=c.prepareStatement("SELECT session_id,checked_at,method FROM attendance WHERE student_id=? ORDER BY checked_at DESC")) {
            p.setString(1,user);
            try(ResultSet r=p.executeQuery()){while(r.next())rows.add(Map.of("sessionId",r.getString(1),"checkedAt",r.getString(2),"method",r.getString(3)));}
        }
        reply(x,200,rows);
    }
    private static void createLeave(HttpExchange x,String user) throws Exception {
        JsonNode n=body(x);
        try(Connection c=db()) {
            if(!role(c,user).equals("student")) {reply(x,403,Map.of("error","Chỉ sinh viên tạo đơn"));return;}
            try(PreparedStatement p=c.prepareStatement("INSERT OR IGNORE INTO sessions(id,lecturer_id,course_name,starts_at,ends_at,is_open) VALUES(?,?,?,?,?,0)")) {
                p.setString(1,required(n,"sessionId"));p.setString(2,required(n,"lecturerId"));
                p.setString(3,required(n,"courseName"));p.setString(4,required(n,"startsAt"));
                p.setString(5,required(n,"endsAt"));p.executeUpdate();
            }
            try(PreparedStatement p=c.prepareStatement("INSERT INTO leaves(student_id,session_id,submitted_name,reason,created_at) VALUES(?,?,?,?,?)",Statement.RETURN_GENERATED_KEYS)) {
                p.setString(1,user);p.setString(2,required(n,"sessionId"));
                p.setString(3,required(n,"studentName"));p.setString(4,required(n,"reason"));p.setString(5,Instant.now().toString());p.executeUpdate();
                try(ResultSet keys=p.getGeneratedKeys()) {reply(x,201,Map.of("id",keys.next()?keys.getLong(1):0));}
            }
        }
    }
    private static void listLeaves(HttpExchange x,String user) throws Exception {
        List<Map<String,Object>> rows=new ArrayList<>();
        try(Connection c=db()) {
            String role=role(c,user);
            String sql="SELECT l.id,l.student_id,l.submitted_name,s.lecturer_id,s.id,s.course_name,s.starts_at,l.reason,l.status,l.created_at FROM leaves l JOIN users u ON u.id=l.student_id JOIN sessions s ON s.id=l.session_id WHERE "+
                (role.equals("student")?"l.student_id=?":"s.lecturer_id=?")+" ORDER BY l.created_at DESC";
            try(PreparedStatement p=c.prepareStatement(sql)) {
                p.setString(1,user);
                try(ResultSet r=p.executeQuery()) {
                    while(r.next()) rows.add(Map.of(
                        "id",Long.toString(r.getLong(1)),"studentId",r.getString(2),
                        "studentName",r.getString(3),"lecturerId",r.getString(4),
                        "sessionId",r.getString(5),"courseName",r.getString(6),
                        "sessionStart",r.getString(7),"reason",r.getString(8),
                        "status",r.getString(9),"createdAt",r.getString(10)));
                }
            }
        }
        reply(x,200,rows);
    }
    private static void reviewLeave(HttpExchange x,String user) throws Exception {
        JsonNode n=body(x);
        try(Connection c=db();PreparedStatement p=c.prepareStatement(
            "UPDATE leaves SET status=? WHERE id=? AND session_id IN (SELECT id FROM sessions WHERE lecturer_id=?)")) {
            p.setString(1,n.path("approved").asBoolean()?"approved":"rejected");
            p.setLong(2,Long.parseLong(required(n,"id")));p.setString(3,user);
            if(p.executeUpdate()==0) {reply(x,403,Map.of("error","Không có quyền duyệt"));return;}
        }
        reply(x,200,Map.of("ok",true));
    }
}
