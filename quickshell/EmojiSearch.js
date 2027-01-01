function normalize(text) {
    return text.toLowerCase().replace(/[-_:/]+/g, " ").trim();
}

function prepare(row) {
    return { glyph: row[0], name: row[1], group: row[2], normalizedName: normalize(row[1]),
        terms: normalize(row[1] + " " + row[3]) };
}

function filter(entries, query, category, usage) {
    const term = normalize(query);
    if (!term && category === -1) return entries;
    const words = term.split(/\s+/);
    const matches = [];
    const priority = [];
    for (const entry of entries) {
        if (category >= 0 && category !== entry.group) continue;
        if (category < -1 && !usage[entry.glyph]) continue;
        if (term && (entry.glyph === query || entry.normalizedName === term))
            priority.push(entry);
        else if (!term || words.every(word => entry.terms.includes(word)))
            matches.push(entry);
    }
    if (category < -1) {
        matches.sort((a, b) => {
            const x = usage[a.glyph], y = usage[b.glyph];
            return (category === -3 ? y.count - x.count : 0) || y.order - x.order;
        });
    }
    return priority.concat(matches);
}
