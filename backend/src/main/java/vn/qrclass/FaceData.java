package vn.qrclass;

import com.fasterxml.jackson.databind.JsonNode;
import java.nio.ByteBuffer;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.Base64;
import javax.crypto.Cipher;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;

/**
 * Xử lý đặc trưng khuôn mặt.
 * App biến ảnh khuôn mặt thành 256 số (gọi là vector). Hai ảnh cùng một người cho hai vector gần giống nhau.
 */
final class FaceData {
    private static final int LENGTH = 256;           // số phần tử của một vector
    private static final double MIN_MATCH = 0.34;    // giống từ mức này trở lên thì coi là cùng một người
    private static final int IV_BYTES = 12;          // độ dài số ngẫu nhiên mà AES-GCM cần
    private static SecretKey key;                    // khóa mã hóa vector

    private FaceData() {}

    /** Đọc khóa từ file face.key. Lần chạy đầu chưa có file thì tạo khóa mới. */
    static void loadKey() throws Exception {
        Path file = Database.FOLDER.resolve("face.key");
        if (!Files.exists(file)) {
            byte[] random = new byte[32];
            new SecureRandom().nextBytes(random);
            Files.writeString(file, Base64.getEncoder().encodeToString(random));   // lưu lại để lần sau dùng tiếp
        }
        key = new SecretKeySpec(Base64.getDecoder().decode(Files.readString(file)), "AES");
    }

    /** Lấy vector từ JSON của app và kiểm tra có hợp lệ không. */
    static double[] read(JsonNode body) {
        JsonNode list = body.path("embedding");
        if (!list.isArray() || list.size() != LENGTH) {
            throw new ApiException(400, "Cần chụp khuôn mặt để xác minh");
        }
        double[] vector = new double[LENGTH];
        double sumOfSquares = 0;
        for (int i = 0; i < LENGTH; i++) {
            vector[i] = list.get(i).asDouble(Double.NaN);   // không phải số thì thành NaN
            sumOfSquares += vector[i] * vector[i];
        }
        // Vector đúng có độ dài gần bằng 1. Viết dạng !(...) để loại luôn trường hợp NaN.
        if (!(sumOfSquares >= 0.5 && sumOfSquares <= 1.5)) {
            throw new ApiException(400, "Dữ liệu khuôn mặt không hợp lệ");
        }
        return vector;
    }

    /** So hai khuôn mặt bằng độ tương đồng cosine: 1 là giống hệt, 0 là không liên quan. */
    static boolean isSamePerson(double[] a, double[] b) {
        double dot = 0;       // tích vô hướng của a và b
        double lengthA = 0;   // bình phương độ dài của a
        double lengthB = 0;   // bình phương độ dài của b
        for (int i = 0; i < LENGTH; i++) {
            dot += a[i] * b[i];
            lengthA += a[i] * a[i];
            lengthB += b[i] * b[i];
        }
        return dot / Math.sqrt(lengthA * lengthB) >= MIN_MATCH;
    }

    /** Mã hóa vector trước khi lưu. Kết quả gồm: 12 byte ngẫu nhiên + dữ liệu đã mã hóa. */
    static byte[] encrypt(double[] vector) throws Exception {
        byte[] iv = new byte[IV_BYTES];
        new SecureRandom().nextBytes(iv);   // mỗi lần mã hóa dùng một số ngẫu nhiên mới
        ByteBuffer plain = ByteBuffer.allocate(LENGTH * Double.BYTES);
        for (double value : vector) plain.putDouble(value);   // đổi các số thành dãy byte
        Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
        aes.init(Cipher.ENCRYPT_MODE, key, new GCMParameterSpec(128, iv));
        byte[] secret = aes.doFinal(plain.array());
        return ByteBuffer.allocate(iv.length + secret.length).put(iv).put(secret).array();   // nối hai phần
    }

    /** Giải mã dữ liệu đã lưu để lấy lại vector. */
    static double[] decrypt(byte[] saved) throws Exception {
        byte[] iv = Arrays.copyOf(saved, IV_BYTES);   // 12 byte đầu là số ngẫu nhiên
        Cipher aes = Cipher.getInstance("AES/GCM/NoPadding");
        aes.init(Cipher.DECRYPT_MODE, key, new GCMParameterSpec(128, iv));
        ByteBuffer plain = ByteBuffer.wrap(aes.doFinal(saved, IV_BYTES, saved.length - IV_BYTES));
        double[] vector = new double[LENGTH];
        for (int i = 0; i < LENGTH; i++) vector[i] = plain.getDouble();   // đổi byte về lại số
        return vector;
    }
}
