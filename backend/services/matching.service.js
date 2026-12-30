// Pure, deterministic LostLoop Phase 10.2 matching. No database or network calls.
export const MATCHING_WEIGHTS = Object.freeze({
  name: 25, features: 25, category: 20, color: 15, location: 10, date: 5,
});
export const MATCHING_THRESHOLDS = Object.freeze({ review: 50, strong: 80 });

const CATEGORIES = new Set([
  'electronics', 'bags', 'wallets', 'keys', 'documents', 'clothing',
  'accessories', 'books', 'phones', 'glasses', 'bottles', 'other',
]);

// Conservative vocabulary. Distinct entries are not interchangeable.
const ITEM_ALIASES = {
  backpack: ['backpack', 'backpacks', 'rucksack', 'rucksacks', 'school bag', 'school bags'],
  handbag: ['handbag', 'handbags', 'purse bag', 'tote bag'],
  bag: ['bag', 'bags'],
  phone: ['phone', 'phones', 'mobile phone', 'cell phone', 'smartphone', 'smartphones', 'mobile'],
  laptop: ['laptop', 'laptops', 'notebook computer'],
  tablet: ['tablet', 'tablets', 'ipad'],
  earbuds: ['earbuds', 'earbud', 'earphones', 'airpods'],
  headphones: ['headphones', 'headset'],
  charger: ['charger', 'chargers', 'charging adapter', 'power adapter'],
  cable: ['cable', 'cables', 'charging cable', 'usb cable'],
  powerbank: ['power bank', 'powerbank', 'power banks'],
  mouse: ['mouse', 'computer mouse'],
  calculator: ['calculator', 'calculators'],
  wallet: ['wallet', 'wallets', 'billfold'],
  key: ['key', 'keys', 'keyring', 'key ring', 'keychain', 'key chain'],
  idcard: ['id card', 'id cards', 'identity card', 'student card', 'student id', 'university card'],
  document: ['document', 'documents', 'certificate', 'certificates'],
  notebook: ['notebook', 'notebooks', 'notepad', 'notepads'],
  book: ['book', 'books', 'textbook', 'textbooks'],
  bottle: ['water bottle', 'bottle', 'bottles', 'water bottles', 'flask'],
  umbrella: ['umbrella', 'umbrellas'],
  watch: ['watch', 'watches', 'wristwatch', 'smartwatch'],
  glasses: ['glasses', 'spectacles', 'eyeglasses'],
  sunglasses: ['sunglasses'],
  jacket: ['jacket', 'jackets', 'coat', 'coats'],
  hoodie: ['hoodie', 'hoodies', 'sweatshirt'],
  shirt: ['shirt', 'shirts', 't shirt', 'tshirt'],
  cap: ['cap', 'caps', 'hat', 'hats'],
  shoes: ['shoe', 'shoes', 'sneaker', 'sneakers'],
  pen: ['pen', 'pens'],
  pencil: ['pencil', 'pencils'],
  ring: ['ring', 'rings'],
  bracelet: ['bracelet', 'bracelets'],
};
const COLOR_ALIASES = {
  black: ['black'], white: ['white'], gray: ['gray', 'grey'],
  blue: ['blue', 'navy'], red: ['red', 'maroon'], green: ['green'],
  brown: ['brown'], beige: ['beige', 'tan'], yellow: ['yellow'],
  orange: ['orange'], pink: ['pink'], purple: ['purple', 'violet'],
  silver: ['silver'], gold: ['gold'],
};
const STOP = new Set((
  'a an the and or of on in at to from for with without is are was were be been ' +
  'it its this that these those has have had there here my your their our i we ' +
  'lost found item items thing things please contact return owner finder student ' +
  'university campus comsats near around today yesterday tomorrow unknown ' +
  'very really good nice normal common visible small large medium big little ' +
  'new old some one two three four five color colour colored coloured main ' +
  'same similar condition details description type front back side top bottom ' +
  'looks look looking seen see photo picture image dark light plain ' +
  'not no never missing maybe possibly could might appears'
).split(' '));
const FEATURE_WORDS = {
  zipper: 'zipper', zippers: 'zipper', zip: 'zipper', zipped: 'zipper', zips: 'zipper',
  pocket: 'pocket', pockets: 'pocket', strap: 'strap', straps: 'strap',
  scratch: 'scratch', scratches: 'scratch', scratched: 'scratch',
  sticker: 'sticker', stickers: 'sticker', striped: 'stripe', stripes: 'stripe',
  stripe: 'stripe', handle: 'handle', handles: 'handle', buttons: 'button',
  dents: 'dent', cracked: 'crack', cracks: 'crack', logos: 'logo',
};
const GENERIC_FEATURES = new Set(['zipper', 'pocket', 'strap', 'handle', 'button', 'logo', 'cover', 'case', 'screen']);

function normalize(value) {
  return typeof value === 'string'
    ? value.slice(0, 4000).normalize('NFKD').replace(/\p{M}/gu, '')
      .toLowerCase().replace(/[^\p{L}\p{N}]+/gu, ' ').trim()
    : '';
}
function words(value) {
  // Remove simple negative phrases before extracting positive evidence.
  // This is deliberately conservative, not full natural-language parsing.
  const positive = typeof value === 'string' ? value.slice(0, 4000)
    .replace(/\b(?:no|not|without|never)\s+[^.!?,;]+/giu, ' ') : '';
  return normalize(positive).split(' ').filter(Boolean);
}
function nonblank(value) {
  return typeof value === 'string' && value.trim() !== '';
}
function entries(aliases) {
  return Object.entries(aliases).flatMap(([key, variants]) =>
    variants.map(value => ({ key, parts: words(value) })))
    .sort((a, b) => b.parts.length - a.parts.length);
}
const ITEM_ENTRIES = entries(ITEM_ALIASES);
const COLOR_ENTRIES = entries(COLOR_ALIASES);

// Longest phrase first, so "school bag" is backpack rather than generic bag.
function extract(tokens, dictionary) {
  const values = new Set();
  const rest = [];
  for (let i = 0; i < tokens.length;) {
    const match = dictionary.find(({ parts }) =>
      parts.every((part, j) => tokens[i + j] === part));
    if (match) {
      values.add(match.key);
      i += match.parts.length;
    } else {
      rest.push(tokens[i++]);
    }
  }
  return { values, rest };
}
function meaningful(tokens) {
  return new Set(tokens.filter(token =>
    token.length >= 2 && !STOP.has(token) && !/^\p{N}+$/u.test(token)));
}
function intersection(a, b) {
  return [...a].filter(value => b.has(value)).sort();
}
function dice(a, b) {
  return a.size && b.size ? 2 * intersection(a, b).length / (a.size + b.size) : 0;
}

function describe(listing) {
  const title = extract(words(listing.title), ITEM_ENTRIES);
  const titleColors = extract(title.rest, COLOR_ENTRIES);
  const body = extract(words(listing.description), ITEM_ENTRIES);
  const bodyColors = extract(body.rest, COLOR_ENTRIES);

  // The main item and color in the title take priority. Descriptions often
  // mention secondary items or accent colors, so use them only as fallback.
  const types = title.values.size ? title.values : body.values;
  const colors = titleColors.values.size ? titleColors.values : bodyColors.values;
  const nameWords = meaningful(titleColors.rest);
  // For recognized items, leftover title words can be distinctive features.
  // For unknown items the title words already contribute to the name score.
  const raw = [...bodyColors.rest, ...(types.size ? titleColors.rest : [])];
  const features = meaningful(raw.map(token => FEATURE_WORDS[token] ?? token));
  if (!types.size) {
    for (const word of nameWords) features.delete(FEATURE_WORDS[word] ?? word);
  }
  // Generic hardware alone is too weak to distinguish similar objects.
  for (const word of GENERIC_FEATURES) features.delete(word);
  return { types, colors, nameWords, features };
}

function coordinates(listing) {
  const { latitude, longitude } = listing;
  return typeof latitude === 'number' && Number.isFinite(latitude) &&
    typeof longitude === 'number' && Number.isFinite(longitude) &&
    Math.abs(latitude) <= 90 && Math.abs(longitude) <= 180
    ? { latitude, longitude } : null;
}
function distance(a, b) {
  const rad = Math.PI / 180;
  const dLat = (b.latitude - a.latitude) * rad;
  const dLon = (b.longitude - a.longitude) * rad;
  const h = Math.sin(dLat / 2) ** 2 +
    Math.cos(a.latitude * rad) * Math.cos(b.latitude * rad) * Math.sin(dLon / 2) ** 2;
  return 6371000 * 2 * Math.asin(Math.sqrt(Math.min(1, Math.max(0, h))));
}
function day(value) {
  // Actual Firestore Timestamp supports toMillis(). Date fixtures supported too.
  // Campus local calendar day (Pakistan UTC+05:00), not upload time.
  let ms;
  try {
    ms = value instanceof Date ? value.getTime()
      : typeof value?.toMillis === 'function' ? value.toMillis() : NaN;
  } catch {
    return null;
  }
  return typeof ms === 'number' && Number.isFinite(ms) && Math.abs(ms) <= 8.64e15
    ? Math.floor((ms + 5 * 3600000) / 86400000) : null;
}
function emptyComponents() {
  return { name: 0, features: 0, category: 0, color: 0, location: 0, date: 0 };
}
function rejected(reason) {
  return {
    eligible: false, score: 0, rawScore: 0, decision: 'ignore',
    components: emptyComponents(), reasonCodes: [reason],
    sharedFeatures: [], distanceMeters: null, incidentDayGap: null,
  };
}

/**
 * Score a pair of trusted listing records: { ...doc.data(), id: doc.id }.
 * 'score' is a heuristic, NOT a probability or ownership verification.
 * Invalid/ineligible pairs are safely ignored. No input is mutated.
 */
export function scoreListingPair(left, right) {
  if (!left || !right || typeof left !== 'object' || typeof right !== 'object' ||
      !nonblank(left.id) || !nonblank(right.id) ||
      !nonblank(left.ownerId) || !nonblank(right.ownerId) ||
      !nonblank(left.title) || !nonblank(right.title)) return rejected('invalid_listing');
  if (left.id === right.id) return rejected('same_listing');
  if (left.ownerId === right.ownerId) return rejected('same_owner');
  if (left.status !== 'active' || right.status !== 'active') return rejected('inactive_listing');
  if (!['lost', 'found'].includes(left.type) || !['lost', 'found'].includes(right.type) ||
      left.type === right.type) return rejected('not_opposite_types');

  const a = coordinates(left), b = coordinates(right);
  // An absent pair is valid for a remote report; malformed pairs are not.
  if ((!a && (left.latitude != null || left.longitude != null)) ||
      (!b && (right.latitude != null || right.longitude != null))) {
    return rejected('invalid_coordinates');
  }
  const lost = left.type === 'lost' ? left : right;
  const found = left.type === 'found' ? left : right;
  const lostDay = day(lost.incidentDate), foundDay = day(found.incidentDate);
  const gap = lostDay === null || foundDay === null ? null : foundDay - lostDay;
  if (gap !== null && gap < 0) return rejected('found_before_lost');

  const x = describe(left), y = describe(right);
  const reasonCodes = [];
  const components = emptyComponents();
  const sharedTypes = intersection(x.types, y.types);
  // Generic bag can be a backpack or handbag, but is weaker evidence.
  const bagFamily = new Set(['bag', 'backpack', 'handbag']);
  const genericBag = (x.types.has('bag') && [...y.types].some(t => bagFamily.has(t))) ||
    (y.types.has('bag') && [...x.types].some(t => bagFamily.has(t)));
  if (x.types.size && y.types.size && !sharedTypes.length && !genericBag) {
    return rejected('different_item_types');
  }
  if (sharedTypes.length) components.name = x.types.size === 1 && y.types.size === 1
    ? MATCHING_WEIGHTS.name : Math.round(MATCHING_WEIGHTS.name * dice(x.types, y.types));
  else if (genericBag) components.name = 18;
  else components.name = Math.round(MATCHING_WEIGHTS.name * dice(x.nameWords, y.nameWords));

  const sharedFeatures = intersection(x.features, y.features);
  // One shared word is weak even if it is the only feature on both listings.
  components.features = Math.round(MATCHING_WEIGHTS.features *
    dice(x.features, y.features) * Math.min(1, sharedFeatures.length / 2));
  const specific = item => {
    const c = normalize(item.category), t = normalize(item.title);
    if (['electronics','other'].includes(c) && /\b(smartphones?|phones?|iphones?|mobiles?)\b/.test(t)) return 'phones';
    if (['accessories','other'].includes(c)) {
      if (/\b(glasses|eyeglasses|sunglasses|spectacles)\b/.test(t)) return 'glasses';
      if (/\b(bottles?|flasks?)\b/.test(t)) return 'bottles';
    }
    return c;
  };
  const cx = specific(left), cy = specific(right);
  const categoryKnown = c => CATEGORIES.has(c) && c !== 'other';
  const categoryConflict = categoryKnown(cx) && categoryKnown(cy) && cx !== cy;
  if (categoryKnown(cx) && cx === cy) components.category = MATCHING_WEIGHTS.category;
  else if (categoryConflict) reasonCodes.push('category_conflict');
  else reasonCodes.push('category_unknown');

  const colorConflict = x.colors.size > 0 && y.colors.size > 0 &&
    intersection(x.colors, y.colors).length === 0;
  if (colorConflict) reasonCodes.push('color_conflict');
  else if (!x.colors.size || !y.colors.size) reasonCodes.push('color_unknown');
  else components.color = Math.round(MATCHING_WEIGHTS.color * dice(x.colors, y.colors));

  const meters = a && b ? distance(a, b) : null;
  if (meters !== null) {
    components.location = meters <= 100 ? 10 : meters <= 300 ? 7 :
      meters <= 750 ? 4 : meters <= 1500 ? 1 : 0;
  } else {
    // Text is weaker than precise proximity. Never invent coordinates.
    const place = normalize(left.location);
    const other = normalize(right.location);
    const generic = new Set(['unknown', 'not sure', 'not known', 'anywhere', 'somewhere', 'n a', 'na']);
    if (place.length >= 3 && place === other && !generic.has(place)) {
      components.location = 7;
      reasonCodes.push('incident_place_text_match');
    } else {
      reasonCodes.push('incident_distance_unknown');
    }
  }
  if (gap === null) reasonCodes.push('incident_date_unknown');
  else components.date = gap <= 1 ? 5 : gap <= 3 ? 4 : gap <= 7 ? 3 : gap <= 30 ? 1 : 0;

  const rawScore = Object.values(components).reduce((sum, value) => sum + value, 0);
  let score = rawScore;
  // Location/date/category cannot create a candidate without textual evidence.
  if (components.name === 0 && sharedFeatures.length < 2) {
    reasonCodes.push('insufficient_item_evidence');
    score = Math.min(score, MATCHING_THRESHOLDS.review - 1);
  }
  // High scores require a clear type and at least two independent feature words.
  // Conflicting or missing primary evidence is for review, never strong.
  if (!sharedTypes.length || x.types.size !== 1 || y.types.size !== 1 ||
      sharedFeatures.length < 2 || colorConflict || categoryConflict || gap === null) {
    reasonCodes.push('strong_evidence_incomplete');
    score = Math.min(score, MATCHING_THRESHOLDS.strong - 1);
  }
  return {
    eligible: true, score, rawScore,
    decision: score >= MATCHING_THRESHOLDS.strong ? 'strong_candidate'
      : score >= MATCHING_THRESHOLDS.review ? 'review' : 'ignore',
    components, reasonCodes, sharedFeatures,
    distanceMeters: meters === null ? null : Math.round(meters), incidentDayGap: gap,
  };
}

/** Rank already-fetched candidate records; no reads, writes or notifications. */
export function rankCandidates(source, candidates, { limit = 20 } = {}) {
  if (!Array.isArray(candidates)) throw new TypeError('candidates must be an array');
  if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
    throw new RangeError('limit must be an integer from 1 to 100');
  }
  const ranked = candidates.map(candidate => ({
    candidateId: candidate?.id, ...scoreListingPair(source, candidate),
  })).filter(result => result.eligible && result.decision !== 'ignore')
    .sort((a, b) => b.score - a.score ||
      (a.candidateId < b.candidateId ? -1 : a.candidateId > b.candidateId ? 1 : 0));
  const unique = new Map();
  for (const result of ranked) {
    if (!unique.has(result.candidateId)) unique.set(result.candidateId, result);
  }
  return [...unique.values()].slice(0, limit);
}

