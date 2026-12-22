/** Turns checked records into the single file the website reads. */
export function siteData(journal) {
  const entries = Object.values(journal.entries).sort(byTime);
  const corrections = entries.filter((entry) => entry.corrects);

  return {
    project: journal.project,
    days: Object.values(journal.days)
      .sort((a, b) => a.id.localeCompare(b.id))
      .map((day) => ({
        date: day.id,
        question: day.question,
        headline: day.headline,
        evening: day.evening,
        entries: entries
          .filter((entry) => entry.at.startsWith(day.id))
          .map((entry) => ({
            id: entry.id,
            time: entry.at.slice(11, 16),
            kind: entry.kind,
            title: entry.title,
            text: entry.text,
            meaning: entry.meaning,
            corrects: entry.corrects && journal.entries[entry.corrects].title,
            corrections: corrections
              .filter((correction) => correction.corrects === entry.id)
              .map(({ at, title, text }) => ({
                date: at.slice(0, 10),
                title,
                text,
              })),
          })),
      })),
    experiments: Object.values(journal.experiments)
      .sort((a, b) => a.order - b.order)
      .map(({ path, hash, locks, ...experiment }) => experiment),
    documents: Object.values(journal.documents)
      .sort((a, b) => a.order - b.order)
      .map((document) => ({
        question: document.question,
        answer: document.answer,
        why: document.why,
        decisions: Object.values(journal.decisions)
          .filter((decision) => decision.document === document.id)
          .sort(byTime)
          .map((decision) => ({
            id: decision.id,
            date: decision.at.slice(0, 10),
            title: decision.title,
            situation: decision.situation,
            outcome: decision.outcome,
            followed: decision.followed,
            options: decision.options,
            replacedBy:
              decision.supersededBy &&
              journal.decisions[decision.supersededBy].title,
          })),
      })),
    runCount: Object.keys(journal.runs).length,
  };
}

function byTime(a, b) {
  return Date.parse(a.at) - Date.parse(b.at) || a.id.localeCompare(b.id);
}
