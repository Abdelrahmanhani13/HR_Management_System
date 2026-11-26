/// Business rules for employees, mirroring the database constraints.
class EmployeeRules {
  EmployeeRules._();

  // ---------------------------------------------------------------------------
  // Phone: Egyptian mobile = 010 / 011 / 012 / 015 + 8 digits
  // ---------------------------------------------------------------------------
  static final RegExp phonePattern = RegExp(r'^01[0125][0-9]{8}$');

  static final RegExp _intlPhonePrefix =
      RegExp(r'^(?:\+20|0020|20)(1[0125][0-9]{8})$');

  // ---------------------------------------------------------------------------
  // National ID: century (2|3) + YYMMDD + governorate + 5 digits = 14 digits
  // ---------------------------------------------------------------------------
  static final RegExp nationalIdPattern = RegExp(r'^[23][0-9]{13}$');

  static const Set<String> governorateCodes = {
    '01', '02', '03', '04',
    '11', '12', '13', '14', '15', '16', '17', '18', '19',
    '21', '22', '23', '24', '25', '26', '27', '28', '29',
    '31', '32', '33', '34', '35',
    '88', // born abroad
  };

  // ---------------------------------------------------------------------------
  // Salary / contract
  // ---------------------------------------------------------------------------
  static const double minExclusiveSalary = 0;
  static final DateTime minContractDate = DateTime(2008, 1, 1);

  // ---------------------------------------------------------------------------
  // Normalization (same logic as the DB trigger)
  // ---------------------------------------------------------------------------

  /// Converts Arabic-Indic (٠-٩) and Persian (۰-۹) digits to ASCII digits.
  static String normalizeDigits(String input) {
    final buffer = StringBuffer();
    for (final unit in input.runes) {
      if (unit >= 0x0660 && unit <= 0x0669) {
        buffer.writeCharCode(unit - 0x0660 + 0x30);
      } else if (unit >= 0x06F0 && unit <= 0x06F9) {
        buffer.writeCharCode(unit - 0x06F0 + 0x30);
      } else {
        buffer.writeCharCode(unit);
      }
    }
    return buffer.toString();
  }

  /// ASCII digits, no spaces/dashes, and +20 / 0020 / 20 prefix -> 0.
  static String normalizePhone(String raw) {
    var v = normalizeDigits(raw).replaceAll(RegExp(r'[\s\-]'), '');
    final m = _intlPhonePrefix.firstMatch(v);
    if (m != null) v = '0${m.group(1)}';
    return v;
  }

  static String normalizeNationalId(String raw) =>
      normalizeDigits(raw.trim());

  // ---------------------------------------------------------------------------
  // National ID parsing
  // ---------------------------------------------------------------------------

  /// Birth date embedded in the national ID, or null if it is not a real date
  /// (e.g. 30 February).
  static DateTime? birthDateFromNationalId(String nid) {
    if (!nationalIdPattern.hasMatch(nid)) return null;
    final year = (nid[0] == '2' ? 1900 : 2000) + int.parse(nid.substring(1, 3));
    final month = int.parse(nid.substring(3, 5));
    final day = int.parse(nid.substring(5, 7));
    final date = DateTime(year, month, day);
    // DateTime rolls invalid dates over, so verify nothing changed.
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  /// 13th digit: odd = male, even = female.
  static bool isMaleFromNationalId(String nid) => int.parse(nid[12]).isOdd;

  static bool isValidGovernorate(String nid) =>
      nid.length >= 9 && governorateCodes.contains(nid.substring(7, 9));

  /// True when [nid] is complete and fully valid (format, real date,
  /// not in the future, valid governorate).
  static bool isValidNationalId(String nid) {
    if (!nationalIdPattern.hasMatch(nid)) return false;
    final birth = birthDateFromNationalId(nid);
    if (birth == null || birth.isAfter(DateTime.now())) return false;
    return isValidGovernorate(nid);
  }
}
