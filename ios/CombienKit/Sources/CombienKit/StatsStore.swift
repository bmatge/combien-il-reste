import Foundation
import SQLite3

/// Lecture seule de `stats.db` (statistiques pré-calculées au build par
/// `scripts/build_app_db.js`). Un `actor` : aucun accès sur le thread principal.
///
/// Schéma : `stats(prenom PRIMARY KEY, total_naissances, data BLOB)`, où `data`
/// est le JSON compressé en DEFLATE brut (RFC 1951).
public actor StatsStore {
  public enum StoreError: Error, CustomStringConvertible {
    case open(String)
    case query(String)
    case lfsPointer

    public var description: String {
      switch self {
      case .open(let m): return "Ouverture de stats.db impossible : \(m)"
      case .query(let m): return "Requête SQLite en échec : \(m)"
      case .lfsPointer: return "stats.db est un pointeur Git LFS : lancer `git lfs pull`."
      }
    }
  }

  private var db: OpaquePointer?
  private var getStmt: OpaquePointer?
  private var searchStmt: OpaquePointer?
  private let decoder = JSONDecoder.combien

  private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

  public init(url: URL) throws {
    let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
    if size > 0 && size < 1_000_000 { throw StoreError.lfsPointer }

    // `immutable=1` : pas de verrou ni de journal, la base est dans le bundle en lecture seule.
    var comps = URLComponents()
    comps.scheme = "file"
    comps.path = url.path
    comps.queryItems = [URLQueryItem(name: "immutable", value: "1")]
    let uri = comps.string ?? "file:\(url.path)?immutable=1"

    var handle: OpaquePointer?
    let rc = sqlite3_open_v2(uri, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)
    guard rc == SQLITE_OK, let handle else {
      let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "code \(rc)"
      sqlite3_close(handle)
      throw StoreError.open(message)
    }
    db = handle

    getStmt = try Self.prepare(handle, "SELECT data FROM stats WHERE prenom = ?")
    searchStmt = try Self.prepare(handle, """
      SELECT prenom FROM stats
      WHERE prenom LIKE ? || '%' ESCAPE '\\'
      ORDER BY (prenom = ?) DESC, total_naissances DESC, prenom
      LIMIT ?
      """)
  }

  deinit {
    sqlite3_finalize(getStmt)
    sqlite3_finalize(searchStmt)
    sqlite3_close(db)
  }

  private static func prepare(_ db: OpaquePointer, _ sql: String) throws -> OpaquePointer {
    var stmt: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else {
      throw StoreError.query(String(cString: sqlite3_errmsg(db)))
    }
    return stmt
  }

  /// Stats complètes d'un prénom (la saisie est normalisée), ou nil s'il est inconnu.
  public func stats(for prenom: String) throws -> PrenomStats? {
    guard let json = try rawJSON(for: prenom) else { return nil }
    return try decoder.decode(PrenomStats.self, from: json)
  }

  /// JSON décompressé, tel que le renvoie l'API web.
  public func rawJSON(for prenom: String) throws -> Data? {
    guard let stmt = getStmt else { return nil }
    defer { sqlite3_reset(stmt) }
    sqlite3_bind_text(stmt, 1, Format.normalize(prenom), -1, Self.transient)
    guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
    return try Self.inflate(stmt, column: 0)
  }

  /// Autocomplétion par préfixe : correspondance exacte d'abord, puis les plus donnés.
  public func search(_ query: String, limit: Int = 8) -> [String] {
    let norm = Format.normalize(query)
    guard !norm.isEmpty, let stmt = searchStmt else { return [] }
    defer { sqlite3_reset(stmt) }
    sqlite3_bind_text(stmt, 1, Self.escapeLike(norm), -1, Self.transient)
    sqlite3_bind_text(stmt, 2, norm, -1, Self.transient)
    sqlite3_bind_int(stmt, 3, Int32(limit))
    var out: [String] = []
    while sqlite3_step(stmt) == SQLITE_ROW {
      if let c = sqlite3_column_text(stmt, 0) { out.append(String(cString: c)) }
    }
    return out
  }

  /// Parcourt tous les prénoms (tests de décodage exhaustifs).
  public func forEach(_ body: (PrenomStats) throws -> Void) throws {
    guard let db else { return }
    let stmt = try Self.prepare(db, "SELECT data FROM stats ORDER BY prenom")
    defer { sqlite3_finalize(stmt) }
    while sqlite3_step(stmt) == SQLITE_ROW {
      try body(decoder.decode(PrenomStats.self, from: Self.inflate(stmt, column: 0)))
    }
  }

  public func meta() -> [String: String] {
    guard let db, let stmt = try? Self.prepare(db, "SELECT key, value FROM meta") else { return [:] }
    defer { sqlite3_finalize(stmt) }
    var out: [String: String] = [:]
    while sqlite3_step(stmt) == SQLITE_ROW {
      if let k = sqlite3_column_text(stmt, 0), let v = sqlite3_column_text(stmt, 1) {
        out[String(cString: k)] = String(cString: v)
      }
    }
    return out
  }

  public func palmares() -> Palmares? {
    meta()["palmares"].flatMap { try? decoder.decode(Palmares.self, from: Data($0.utf8)) }
  }

  /// Échappe `%`, `_` et `\` pour un `LIKE … ESCAPE '\'`.
  static func escapeLike(_ s: String) -> String {
    var out = ""
    for ch in s {
      if ch == "\\" || ch == "%" || ch == "_" { out.append("\\") }
      out.append(ch)
    }
    return out
  }

  private static func inflate(_ stmt: OpaquePointer, column: Int32) throws -> Data {
    guard let bytes = sqlite3_column_blob(stmt, column) else { throw StoreError.query("blob vide") }
    let blob = Data(bytes: bytes, count: Int(sqlite3_column_bytes(stmt, column)))
    // `.zlib` chez Apple = DEFLATE brut, sans en-tête : le format de `zlib.deflateRawSync`.
    return try (blob as NSData).decompressed(using: .zlib) as Data
  }
}
