export default function EasterEgg({ egg }) {
  if (!egg) return null

  return (
    <div
      className={`mt-4 px-4 py-2.5 rounded-xl text-sm font-medium border ${
        egg.blink
          ? 'bg-rouge-clair border-rouge text-rouge animate-pulse'
          : 'bg-ambre-clair border-ambre-bordure text-ambre-fonce'
      }`}
    >
      {egg.icon && <span className="mr-2">{egg.icon}</span>}
      {egg.message}
    </div>
  )
}
