import 'package:ahu_aio/jwapp/models/room_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('校区、建筑、名称查询一致，屏蔽虚拟与停用教室', () {
    const campus = CampusModel(id: '1', name: '磬苑');
    const a = BuildingModel(id: 'a', name: 'A楼');
    const b = BuildingModel(id: 'b', name: 'B楼');
    const rooms = [
      RoomModel(id: '1', name: 'A101', buildingId: 'a'),
      RoomModel(id: '2', name: 'B201', buildingId: 'b'),
      RoomModel(id: '3', name: 'A101', buildingId: 'c', campusName: '龙河'),
      RoomModel(id: '4', name: 'A102', buildingId: 'a', virtualRoom: true),
      RoomModel(id: '5', name: 'A103', buildingId: 'a', enabled: false),
      RoomModel(id: '6', name: 'C301', campusName: '磬苑'),
    ];
    expect(
      filterCampusRooms(
        rooms,
        campus: campus,
        buildings: [a, b],
      ).map((r) => r.id),
      ['1', '2', '6'],
    );
    expect(
      filterCampusRooms(
        rooms,
        campus: campus,
        building: a,
        buildings: [a, b],
      ).map((r) => r.id),
      ['1'],
    );
    expect(
      filterCampusRooms(
        rooms,
        campus: campus,
        buildings: [a, b],
        query: 'a101',
      ).map((r) => r.id),
      ['1'],
    );
  });
}
