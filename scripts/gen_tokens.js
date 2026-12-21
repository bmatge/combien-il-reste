/**
 * Génère les couleurs du web et d'iOS à partir de `shared/tokens.json`.
 *
 *   shared/tokens.json → src/tokens.generated.css   (bloc @theme Tailwind)
 *                      → src/tokens.generated.js    (canvas, graphiques)
 *                      → ios/CombienIlReste/Theme.generated.swift
 *
 * Usage : node scripts/gen_tokens.js [--check]
 * `--check` échoue si un fichier généré n'est pas à jour (pour les tests).
 */
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const { colors } = JSON.parse(fs.readFileSync(path.join(ROOT, 'shared', 'tokens.json'), 'utf8'))
const HEADER = 'Généré par scripts/gen_tokens.js depuis shared/tokens.json — ne pas modifier à la main.'

const camel = (name) => name.replace(/-(\w)/g, (_, c) => c.toUpperCase())

const css = `/* ${HEADER} */
@theme {
${Object.entries(colors).map(([k, v]) => `  --color-${k}: ${v};`).join('\n')}
}
`

const js = `// ${HEADER}
export const COLORS = {
${Object.entries(colors).map(([k, v]) => `  ${camel(k)}: '${v}',`).join('\n')}
}

/** Couleur par nom de jeton (« rouge-clair »), tel qu'utilisé dans shared/content.fr.json. */
export function color(token) {
  return COLORS[token.replace(/-(\\w)/g, (_, c) => c.toUpperCase())]
}
`

const swift = `// ${HEADER}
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
${Object.entries(colors).map(([k, v]) => `  static let ${camel(k)} = Color(hex: 0x${v.slice(1).toUpperCase()})`).join('\n')}

  /// Couleur par nom de jeton (« rouge-clair »), tel qu'utilisé dans content.fr.json.
  static func color(_ token: String) -> Color {
    switch token {
${Object.keys(colors).map((k) => `    case "${k}": return ${camel(k)}`).join('\n')}
    default: return gris
    }
  }
}
`

const outputs = {
  'src/tokens.generated.css': css,
  'src/tokens.generated.js': js,
  'ios/CombienIlReste/Theme.generated.swift': swift,
}

const check = process.argv.includes('--check')
let stale = 0
for (const [rel, content] of Object.entries(outputs)) {
  const file = path.join(ROOT, rel)
  if (check) {
    if (!fs.existsSync(file) || fs.readFileSync(file, 'utf8') !== content) {
      console.error(`✗ ${rel} n'est pas à jour : lancer \`npm run gen:tokens\``)
      stale++
    }
  } else {
    fs.mkdirSync(path.dirname(file), { recursive: true })
    fs.writeFileSync(file, content)
    console.log(`✓ ${rel}`)
  }
}
process.exit(stale ? 1 : 0)
