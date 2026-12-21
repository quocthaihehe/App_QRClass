import { chooseAnchor, classify, clampRadius, distanceM, usableAnchor } from '../src/geo/geo';

const ROOM = { lat: 10.8016, lng: 106.7147, radiusM: 80 };

describe('geo', () => {
  it('khoảng cách haversine khớp giá trị tính tay', () => {
    // 0.001 độ vĩ ≈ 111.2 m.
    expect(distanceM(10.8, 106.7, 10.801, 106.7)).toBeCloseTo(111.2, 0);
    expect(distanceM(10.8, 106.7, 10.8, 106.7)).toBe(0);
  });

  it('chỉ nhận vị trí giảng viên thật và sai số tối đa 50 m làm tâm', () => {
    expect(usableAnchor({ lat: 10.8, lng: 106.7, accuracyM: 50, isMock: false })).toBe(true);
    expect(usableAnchor({ lat: 10.8, lng: 106.7, accuracyM: 51, isMock: false })).toBe(false);
    expect(usableAnchor({ lat: 10.8, lng: 106.7, accuracyM: 5, isMock: true })).toBe(false);
    expect(usableAnchor({ lat: 10.8, lng: 106.7, accuracyM: null, isMock: false })).toBe(false);
    expect(usableAnchor(null)).toBe(false);
  });

  it('không có vị trí dùng được thì tâm là phòng học', () => {
    expect(chooseAnchor(null, ROOM)).toMatchObject({ source: 'room', lat: ROOM.lat, radiusM: 80 });
    const f = chooseAnchor({ lat: 10.9, lng: 106.8, accuracyM: 10, isMock: false }, ROOM, 1000);
    expect(f).toMatchObject({ source: 'lecturer', lat: 10.9, radiusM: 300 });
  });

  it('bán kính bị kẹp trong 20 đến 300 m', () => {
    expect(clampRadius(5)).toBe(20);
    expect(clampRadius(80.4)).toBe(80);
    expect(clampRadius(999)).toBe(300);
  });

  it('cộng sai số của sinh viên vào bán kính, tối đa 30 m', () => {
    const fence = { lat: 10.8, lng: 106.7, radiusM: 50 };
    const at = (m: number) => 10.8 + m / 111_195;
    expect(classify({ lat: at(70), lng: 106.7, accuracyM: 25, isMock: false }, fence).zone).toBe('inside');
    expect(classify({ lat: at(90), lng: 106.7, accuracyM: 500, isMock: false }, fence).zone).toBe('outside');
    expect(classify({ lat: at(10), lng: 106.7, accuracyM: 5, isMock: true }, fence).zone).toBe('mock');
    expect(classify({ lat: null, lng: null, accuracyM: null, isMock: null }, fence)).toEqual({
      distanceM: null,
      zone: 'unknown',
    });
  });
});
