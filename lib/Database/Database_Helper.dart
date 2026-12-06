import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {

  static Database? _database;

  static Future<Database> get database async{

    if(_database != null){
      return _database!;
    }

    _database = await initDb();
    return _database!;
  }

  static Future<Database> initDb() async{

    final dbPath = await getDatabasesPath();
    final path = join(dbPath,"demo.db");

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db,version) async{
        await db.execute(
          'CREATE TABLE dogs('
          'id INTEGER PRIMARY KEY AUTOINCREMENT,'
          'name TEXT,'
          'age INTEGER,'
              ')'
        );
      }
    );
  }

  //INSERT OPERATION :
static Future<int> insertDog(Map<String,Object?>data) async{

    final db = await database;
    return await db.insert(
      'dogs',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace
    );
}

static Future<List<Map<String,Object?>>> getDogs() async{

    final db = await database;
    return await db.query('dogs');
}

static Future<List<Map<String,Object?>>> getDogByAge(int age) async{
    final db = await database;
    return await db.query(
      'dogs',
      where: 'age = ?',
      whereArgs: [age]
    );
}
static Future<List<Map<String,Object?>>> getDogByAgeGreater3(int age) async{
    final db = await database;
    return await db.query(
      'dogs',
      where: 'age > ?',
      whereArgs: [3],
      columns: ['age','name']
    );
}


}