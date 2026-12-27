// Généré par scripts/gen_tokens.js depuis shared/tokens.json — ne pas modifier à la main.
import SwiftUI

extension Color {
  init(hex: UInt32) {
    self.init(
      .sRGB,
      red: Double((hex >> 16) & 0xFF) / 255,
      green: Double((hex >> 8) & 0xFF) / 255,
      blue: Double(hex & 0xFF) / 255,
      opacity: 1
    )
  }
}

enum Theme {
  static let noir = Color(hex: 0x1A1A2E)
  static let creme = Color(hex: 0xFAF9F6)
  static let blanc = Color(hex: 0xFFFFFF)
  static let bleu = Color(hex: 0x2563EB)
  static let bleuClair = Color(hex: 0xDBEAFE)
  static let rouge = Color(hex: 0xDC2626)
  static let rougeClair = Color(hex: 0xFEE2E2)
  static let orange = Color(hex: 0xEA580C)
  static let orangeClair = Color(hex: 0xFFF7ED)
  static let vert = Color(hex: 0x16A34A)
  static let vertClair = Color(hex: 0xDCFCE7)
  static let ambre = Color(hex: 0xD97706)
  static let ambreVif = Color(hex: 0xF59E0B)
  static let ambreClair = Color(hex: 0xFFFBEB)
  static let ambreBordure = Color(hex: 0xFDE68A)
  static let ambreFonce = Color(hex: 0x92400E)
  static let duel = Color(hex: 0xB45309)
  static let gris = Color(hex: 0x6B7280)
  static let grisClair = Color(hex: 0xF3F4F6)
  static let bordure = Color(hex: 0xE5E7EB)
  static let naissancesH = Color(hex: 0x93C5FD)
  static let naissancesF = Color(hex: 0xF9A8D4)
  static let vivantsFond = Color(hex: 0xBBF7D0)

  /// Couleur par nom de jeton (« rouge-clair »), tel qu'utilisé dans content.fr.json.
  static func color(_ token: String) -> Color {
    switch token {
    case "noir": return noir
    case "creme": return creme
    case "blanc": return blanc
    case "bleu": return bleu
    case "bleu-clair": return bleuClair
    case "rouge": return rouge
    case "rouge-clair": return rougeClair
    case "orange": return orange
    case "orange-clair": return orangeClair
    case "vert": return vert
    case "vert-clair": return vertClair
    case "ambre": return ambre
    case "ambre-vif": return ambreVif
    case "ambre-clair": return ambreClair
    case "ambre-bordure": return ambreBordure
    case "ambre-fonce": return ambreFonce
    case "duel": return duel
    case "gris": return gris
    case "gris-clair": return grisClair
    case "bordure": return bordure
    case "naissances-h": return naissancesH
    case "naissances-f": return naissancesF
    case "vivants-fond": return vivantsFond
    default: return gris
    }
  }
}
