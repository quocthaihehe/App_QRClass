package vn.qrclass;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * Tạo và kiểm tra mã QR đổi mỗi 60 giây.
 * Nội dung mã: QRC2|mã buổi học|số thứ tự phút|chữ ký.
 * Chữ ký tính từ khóa bí mật chỉ máy chủ biết, nên sinh viên không tự làm giả mã được.
 */
final class QrCode {
    /** Mỗi mã có hiệu lực trong 60 giây. */
    private static final int SECONDS = 60;
    /** Cho trễ thêm 5 giây, phòng khi mạng chậm. */
    private static final int GRACE_SECONDS = 5;
    /** Khóa bí mật, tạo mới mỗi lần mở máy chủ. */
    private static final byte[] SECRET = new byte[32];

    static {
        new SecureRandom().nextBytes(SECRET);   // điền khóa bằng số ngẫu nhiên
    }

    private QrCode() {}

    /** Tạo mã QR của một buổi học tại thời điểm now (tính bằng giây). */
    static String create(String sessionId, long now) throws Exception {
        long slot = now / SECONDS;   // số thứ tự của phút hiện tại; sang phút mới thì mã đổi
        return "QRC2|" + sessionId + "|" + slot + "|" + sign(sessionId, slot);
    }

    /** Kiểm tra mã: đúng dạng, còn hạn và chữ ký đúng. */
    static boolean isValid(String qr, long now) throws Exception {
        String[] parts = qr.split("\\|");   // tách 4 phần theo dấu |
        if (parts.length != 4 || !parts[0].equals("QRC2")) return false;
        long slot;
        try {
            slot = Long.parseLong(parts[2]);
        } catch (NumberFormatException e) {
            return false;   // phần thời gian không phải là số
        }
        long current = now / SECONDS;
        boolean stillFresh = slot == current;   // mã của phút này
        boolean justExpired = slot == current - 1 && now % SECONDS < GRACE_SECONDS;   // vừa hết hạn dưới 5 giây
        if (!stillFresh && !justExpired) return false;
        // Tự tính lại chữ ký rồi so với chữ ký trong mã
        byte[] expected = sign(parts[1], slot).getBytes(StandardCharsets.UTF_8);
        byte[] received = parts[3].getBytes(StandardCharsets.UTF_8);
        return MessageDigest.isEqual(expected, received);
    }

    /** Lấy mã buổi học nằm trong mã QR. */
    static String sessionOf(String qr) {
        String[] parts = qr.split("\\|");
        if (parts.length != 4) throw new ApiException(400, "QR không hợp lệ");
        return parts[1];
    }

    /** Tính chữ ký bằng thuật toán HMAC-SHA256. */
    private static String sign(String sessionId, long slot) throws Exception {
        Mac hmac = Mac.getInstance("HmacSHA256");
        hmac.init(new SecretKeySpec(SECRET, "HmacSHA256"));   // nạp khóa bí mật
        byte[] result = hmac.doFinal((sessionId + ":" + slot).getBytes(StandardCharsets.UTF_8));
        return HexFormat.of().formatHex(result, 0, 12);       // chỉ lấy 12 byte đầu cho mã QR gọn
    }
}
