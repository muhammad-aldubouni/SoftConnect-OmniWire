import 'package:omni_wire/domain/entities/board.dart';
import 'package:omni_wire/services/boards/boards_service_imp.dart';

/// The two built-in boards.
Board get esp32 => BoardsServiceImp.instance.byName('esp32');
Board get uno => BoardsServiceImp.instance.byName('arduinoUno');
