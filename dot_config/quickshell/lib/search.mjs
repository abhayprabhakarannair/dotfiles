// Launcher search. Every term has to match an entry's name or its other words; better matches first.
// 'text matches inside a word only literally, ^text only at the start.
const EXACT = 200, START = 180, WORD = 160, INITIALS = 140, INSIDE = 100, LOOSE = 80, TYPO = 60;
const OTHER_WORDS = 0.7;

function fold(text) {
    return /^[\x00-\x7f]*$/.test(text) ? text.toLowerCase()
        : text.normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase();
}

function isWord(code) {
    return code >= 97 && code <= 122 || code >= 48 && code <= 57 || code > 127;
}

// One bit per letter, one for digits, one for the rest: a cheap way to rule entries out.
function letters(text) {
    let mask = 0;
    for (let i = 0; i < text.length; i++) {
        const code = text.charCodeAt(i);
        mask |= 1 << (code >= 97 && code <= 122 ? code - 97 : code >= 48 && code <= 57 ? 26 : 27);
    }
    return mask;
}

function field(raw) {
    const text = fold(raw);
    const camel = raw.length === text.length && /[a-z][A-Z]/.test(raw);
    return { raw: raw, text: text, mask: letters(text), camel: camel, starts: null, initials: "" };
}

function findWords(f) {
    const text = f.camel ? f.raw.replace(/([a-z])(?=[A-Z])/g, "$1 ") : f.text;
    const word = /[a-z0-9\x80-\uffff]+/gi;
    let added = 0;
    f.starts = [];
    for (let found = word.exec(text); found; found = word.exec(text)) {
        const from = found.index - added;
        f.starts.push(from);
        f.initials += f.text[from];
        if (f.camel && text[word.lastIndex] === " " && f.raw[word.lastIndex - added] !== " ")
            added++;
    }
}

function parse(query) {
    return query.split(/\s+/).filter(Boolean).map(raw => {
        const kind = raw.length > 1 && (raw[0] === "'" || raw[0] === "^") ? raw[0] : "";
        const text = fold(kind ? raw.slice(1) : raw);
        return { kind: kind, text: text, mask: letters(text) };
    });
}

// Letters in order with gaps: tight runs score near LOOSE, scattered ones near 0.
function loose(term, text) {
    let at = -1;
    for (let i = 0; i < term.length; i++) {
        at = text.indexOf(term[i], at + 1);
        if (at < 0)
            return 0;
    }
    const end = at;
    for (let i = term.length - 2; i >= 0; i--)
        at = text.lastIndexOf(term[i], at - 1);
    return LOOSE * term.length / (end - at + 1);
}

function scoreField(term, f) {
    if ((f.mask & term.mask) !== term.mask)
        return 0;
    const text = f.text, wanted = term.text;
    let at = text.indexOf(wanted);
    if (term.kind === "^" && at !== 0)
        return 0;
    if (at === 0)
        return text.length === wanted.length ? EXACT : START;
    if (at > 0) {
        for (; at > 0; at = text.indexOf(wanted, at + 1))
            if (!isWord(text.charCodeAt(at - 1)) || f.camel && /[a-z][A-Z]/.test(f.raw.slice(at - 1, at + 1)))
                return WORD;
        return INSIDE;
    }
    if (term.kind)
        return 0;
    if (wanted.length > 1) {
        if (!f.starts)
            findWords(f);
        if (f.initials.includes(wanted))
            return INITIALS;
    }
    return loose(wanted, text);
}

// Whether one missing, extra, wrong or swapped letter turns the term into the start of the word at `from`.
function nearly(term, text, from) {
    const first = term.charCodeAt(0), second = term.charCodeAt(1);
    const a = text.charCodeAt(from), b = text.charCodeAt(from + 1);
    if (first !== a && first !== b && second !== a && second !== b)
        return false;
    let i = 0;
    while (i < term.length && term.charCodeAt(i) === text.charCodeAt(from + i))
        i++;
    const rest = term.slice(i + 1), at = from + i;
    return text.startsWith(rest, at + 1)
        || text.startsWith(rest, at)
        || text.startsWith(term.slice(i), at + 1)
        || term[i] === text[at + 1] && term[i + 1] === text[at] && text.startsWith(term.slice(i + 2), at + 2);
}

function typo(term, f) {
    const absent = term.mask & ~f.mask;
    if (term.kind || term.text.length < 4 || (absent & absent - 1) !== 0)
        return 0;
    if (!f.starts)
        findWords(f);
    return f.starts.some(from => nearly(term.text, f.text, from)) ? TYPO : 0;
}

function score(terms, entry, forgiving) {
    let total = 0;
    for (const term of terms) {
        let best = scoreField(term, entry.name);
        if (best < START && entry.words)
            best = Math.max(best, OTHER_WORDS * scoreField(term, entry.words));
        if (forgiving && best < TYPO)
            best = Math.max(best, typo(term, entry.name), entry.words ? OTHER_WORDS * typo(term, entry.words) : 0);
        if (best === 0)
            return 0;
        total += best;
    }
    return total / terms.length;
}

// Results can only shrink while a query is being typed, so the last matches are enough to search.
function narrows(terms, last) {
    return last.length > 0 && terms.length >= last.length
        && last.every((old, i) => old.kind === terms[i].kind && terms[i].text.startsWith(old.text));
}

export class Index {
    constructor() {
        this.clear();
    }

    clear() {
        this.entries = [];
        this.lastTerms = [];
        this.lastFound = [];
    }

    add(item, name, words, key) {
        this.entries.push({ item: item, name: field(name), words: words.length > 0 ? field(words.join(" ")) : null, key: key });
        this.lastTerms = [];
    }

    // `boosts` maps keys to extra points.
    search(query, limit, boosts) {
        if (!(limit > 0))
            return [];
        const terms = parse(query);
        const boostOf = entry => entry.key && boosts[entry.key] || 0;
        const all = this.entries;
        if (terms.length === 0) {
            const first = [], rest = [];
            for (let i = 0; i < all.length; i++) {
                const boost = boostOf(all[i]);
                if (boost > 0)
                    first.push({ item: all[i].item, score: boost, order: i });
                else if (rest.length < limit)
                    rest.push(all[i].item);
            }
            return first.sort(byScore).map(hit => hit.item).concat(rest).slice(0, limit);
        }

        const phrase = terms.length > 1 && terms.every(t => !t.kind) ? terms.map(t => t.text).join(" ") : "";
        const hits = [];
        const keep = (order, base) => {
            const entry = all[order];
            const together = phrase && entry.name.text.includes(phrase) ? 20 : 0;
            const coverage = 10 * Math.min(1, terms[0].text.length / entry.name.text.length);
            const points = base + together + coverage + boostOf(entry);
            if (hits.length === limit && points <= hits[limit - 1].score)
                return;
            let at = hits.length;
            while (at > 0 && hits[at - 1].score < points)
                at--;
            hits.splice(at, 0, { item: entry.item, score: points });
            if (hits.length > limit)
                hits.pop();
        };

        const narrow = narrows(terms, this.lastTerms) ? this.lastFound : null;
        const count = narrow ? narrow.length : all.length;
        const found = [];
        let good = false;
        for (let i = 0; i < count; i++) {
            const order = narrow ? narrow[i] : i;
            const base = score(terms, all[order], false);
            if (base === 0)
                continue;
            found.push(order);
            keep(order, base);
            good = good || base > TYPO;
        }
        this.lastTerms = terms;
        this.lastFound = found;

        if (!good && terms.some(t => !t.kind && t.text.length > 3)) {
            hits.length = 0;
            for (let i = 0; i < all.length; i++) {
                const base = score(terms, all[i], true);
                if (base > 0)
                    keep(i, base);
            }
        }
        return hits.map(hit => hit.item);
    }
}

function byScore(a, b) {
    return b.score - a.score || a.order - b.order;
}
