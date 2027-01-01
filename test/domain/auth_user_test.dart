/// Unit tests for the [AuthUser] entity and [UserRole] enum.
///
/// Verifies immutability, equality, [copyWith], and [toString] contracts.
library;

import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // ─────────────────────────────────────────────────────────────────────────
  // Fixtures
  // ─────────────────────────────────────────────────────────────────────────

  const owner = AuthUser(
    uid: 'uid-owner-1',
    email: 'owner@farm.np',
    displayName: 'Hari Bahadur',
    role: UserRole.owner,
  );

  const member = AuthUser(
    uid: 'uid-member-1',
    email: 'member@farm.np',
    displayName: 'Sita Devi',
    role: UserRole.member,
  );

  // ─────────────────────────────────────────────────────────────────────────
  // UserRole enum
  // ─────────────────────────────────────────────────────────────────────────

  group('UserRole', () {
    test('has owner and member values', () {
      expect(UserRole.values, contains(UserRole.owner));
      expect(UserRole.values, contains(UserRole.member));
      expect(UserRole.values, hasLength(2));
    });

    test('name returns the correct string', () {
      expect(UserRole.owner.name, equals('owner'));
      expect(UserRole.member.name, equals('member'));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // AuthUser construction
  // ─────────────────────────────────────────────────────────────────────────

  group('AuthUser — construction', () {
    test('creates with all fields', () {
      expect(owner.uid, equals('uid-owner-1'));
      expect(owner.email, equals('owner@farm.np'));
      expect(owner.displayName, equals('Hari Bahadur'));
      expect(owner.role, equals(UserRole.owner));
    });

    test('optional fields default to null', () {
      const minimal = AuthUser(uid: 'uid-min', role: UserRole.member);
      expect(minimal.email, isNull);
      expect(minimal.displayName, isNull);
    });

    test('const constructor is supported', () {
      const a = AuthUser(uid: 'u1', role: UserRole.owner);
      const b = AuthUser(uid: 'u1', role: UserRole.owner);
      // const equality via == operator
      expect(a, equals(b));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // Equality and hashCode
  // ─────────────────────────────────────────────────────────────────────────

  group('AuthUser — equality', () {
    test('identical instances are equal', () {
      expect(owner, equals(owner));
    });

    test('two instances with same fields are equal', () {
      const other = AuthUser(
        uid: 'uid-owner-1',
        email: 'owner@farm.np',
        displayName: 'Hari Bahadur',
        role: UserRole.owner,
      );
      expect(owner, equals(other));
      expect(owner.hashCode, equals(other.hashCode));
    });

    test('different uid → not equal', () {
      const other = AuthUser(uid: 'different-uid', role: UserRole.owner);
      expect(owner, isNot(equals(other)));
    });

    test('different role → not equal', () {
      const other = AuthUser(
        uid: 'uid-owner-1',
        email: 'owner@farm.np',
        displayName: 'Hari Bahadur',
        role: UserRole.member, // different
      );
      expect(owner, isNot(equals(other)));
    });

    test('owner and member are not equal', () {
      expect(owner, isNot(equals(member)));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // copyWith
  // ─────────────────────────────────────────────────────────────────────────

  group('AuthUser — copyWith', () {
    test('returns equal instance when no fields overridden', () {
      final copy = owner.copyWith();
      expect(copy, equals(owner));
    });

    test('overrides only the specified fields', () {
      final promoted = member.copyWith(role: UserRole.owner);
      expect(promoted.uid, equals(member.uid));
      expect(promoted.email, equals(member.email));
      expect(promoted.role, equals(UserRole.owner));
    });

    test('can change displayName independently', () {
      final renamed = owner.copyWith(displayName: 'Hari B. Thapa');
      expect(renamed.displayName, equals('Hari B. Thapa'));
      expect(renamed.uid, equals(owner.uid));
      expect(renamed.role, equals(owner.role));
    });

    test('copyWith does not mutate the original', () {
      owner.copyWith(role: UserRole.member);
      expect(owner.role, equals(UserRole.owner));
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // toString
  // ─────────────────────────────────────────────────────────────────────────

  group('AuthUser — toString', () {
    test('includes uid, email, displayName, and role', () {
      final s = owner.toString();
      expect(s, contains('uid-owner-1'));
      expect(s, contains('owner@farm.np'));
      expect(s, contains('Hari Bahadur'));
      expect(s, contains('owner'));
    });
  });
}
