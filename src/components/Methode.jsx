import content from '../utils/content'

const { titre, sections, conclusion_titre, conclusion_texte } = content.methode

export default function Methode({ onClose }) {
  return (
    <div
      className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4"
      onClick={onClose}
    >
      <div
        className="bg-white rounded-2xl max-w-xl lg:max-w-2xl w-full max-h-[80vh] overflow-y-auto p-6 lg:p-8"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-center justify-between mb-4">
          <h2 className="text-xl font-bold text-noir">{titre}</h2>
          <button
            onClick={onClose}
            className="text-gris hover:text-noir text-2xl leading-none cursor-pointer"
          >
            ×
          </button>
        </div>

        <div className="text-sm text-gris space-y-4 leading-relaxed">
          {sections.map((s) => (
            <div key={s.titre}>
              <h3 className="font-semibold text-noir mb-1">{s.titre}</h3>
              {s.texte && <p>{s.texte}</p>}
              {s.liste && (
                <ul className="list-disc ml-4 space-y-1">
                  {s.liste.map((item) => <li key={item}>{item}</li>)}
                </ul>
              )}
            </div>
          ))}

          <div className="border-t border-gris-clair pt-4">
            <p className="font-semibold text-noir">{conclusion_titre}</p>
            <p>{conclusion_texte}</p>
          </div>
        </div>
      </div>
    </div>
  )
}
