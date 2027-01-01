import 'package:drift/drift.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/data/mappers/entity_mappers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/household_user.dart';

/// Data Access Object for Households.
class HouseholdDao {
  final AppDatabase db;

  const HouseholdDao(this.db);

  /// Inserts a new household into the database.
  Future<void> createHousehold(Household household) async {
    await db
        .into(db.households)
        .insert(
          EntityMappers.householdToCompanion(household),
          mode: InsertMode.insertOrAbort,
        );
  }

  /// Retrieves a household by its unique ID.
  Future<Household?> getHouseholdById(String id) async {
    final query = db.select(db.households)..where((tbl) => tbl.id.equals(id));
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.householdToDomain(row) : null;
  }

  /// Retrieves all households.
  Future<List<Household>> getAllHouseholds() async {
    final rows = await db.select(db.households).get();
    return rows.map(EntityMappers.householdToDomain).toList();
  }

  /// Retrieves authorized users for a household.
  Future<List<HouseholdUser>> getHouseholdUsersForHousehold(
    String householdId,
  ) async {
    final query = db.select(db.householdUsers)
      ..where((tbl) => tbl.householdId.equals(householdId));
    final rows = await query.get();
    return rows.map(EntityMappers.householdUserToDomain).toList();
  }

  /// Retrieves a specific household user by auth UID.
  Future<HouseholdUser?> getHouseholdUser(
    String householdId,
    String authUid,
  ) async {
    final query = db.select(db.householdUsers)
      ..where(
        (tbl) =>
            tbl.householdId.equals(householdId) & tbl.authUid.equals(authUid),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.householdUserToDomain(row) : null;
  }

  /// Retrieves households where ownerUserId matches.
  Future<List<Household>> getHouseholdsByOwnerUserId(String ownerUserId) async {
    final query = db.select(db.households)
      ..where((tbl) => tbl.ownerUserId.equals(ownerUserId));
    final rows = await query.get();
    return rows.map(EntityMappers.householdToDomain).toList();
  }

  /// Retrieves households that the user is an active member or owner of.
  Future<List<Household>> getHouseholdsForUser(String authUid) async {
    final ownedHouseholds = await getHouseholdsByOwnerUserId(authUid);
    final ownedIds = ownedHouseholds.map((h) => h.id).toSet();

    final userQuery = db.select(db.householdUsers)
      ..where((tbl) => tbl.authUid.equals(authUid) & tbl.isActive.equals(true));
    final userRows = await userQuery.get();

    final result = List<Household>.from(ownedHouseholds);
    for (final u in userRows) {
      if (!ownedIds.contains(u.householdId)) {
        final hh = await getHouseholdById(u.householdId);
        if (hh != null) {
          result.add(hh);
          ownedIds.add(hh.id);
        }
      }
    }
    return result;
  }

  /// Retrieves an unlinked offline household if one exists.
  Future<Household?> getUnlinkedOfflineHousehold() async {
    final query = db.select(db.households)
      ..where(
        (tbl) =>
            tbl.ownerUserId.equals('local-owner-01') | tbl.ownerUserId.isNull(),
      );
    final row = await query.getSingleOrNull();
    return row != null ? EntityMappers.householdToDomain(row) : null;
  }
}
