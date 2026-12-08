const MAX_BYTES = 65536;
const SECTIONS = 12;
const FIELDS = ['version', 'section', 'checkpoints', 'mechanisms', 'completed', 'flags', 'records'];

const isObject = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const isSection = value => Number.isInteger(value) && value >= 0 && value < SECTIONS;
const isSectionKey = value => /^(0|[1-9]\d?)$/.test(value) && isSection(Number(value));

function isBooleanMap(value) {
  return isObject(value) && Object.entries(value).every(([key, state]) => (
    key.length > 0 && key.length <= 160 && typeof state === 'boolean'
  ));
}

export function parseProgress(text) {
  if (typeof text !== 'string' || text.length > MAX_BYTES || new TextEncoder().encode(text).length > MAX_BYTES) return null;
  let value;
  try {
    value = JSON.parse(text);
  } catch {
    return null;
  }
  if (!isObject(value) || Object.keys(value).length !== FIELDS.length || FIELDS.some(key => !Object.hasOwn(value, key))) return null;
  if (value.version !== 1 || (value.section !== -1 && !isSection(value.section))) return null;
  if (!isObject(value.checkpoints) || !Object.entries(value.checkpoints).every(([key, point]) => (
    isSectionKey(key) && Array.isArray(point) && point.length === 2 && point.every(Number.isFinite)
  ))) return null;
  if (!isObject(value.mechanisms) || !Object.entries(value.mechanisms).every(([key, map]) => (
    (key === '-1' || isSectionKey(key)) && isBooleanMap(map)
  ))) return null;
  if (!Array.isArray(value.completed) || value.completed.length > SECTIONS || !value.completed.every(isSection)) return null;
  if (!isBooleanMap(value.flags) || !isBooleanMap(value.records)) return null;
  return value;
}

export function sameProgress(left, right) {
  const sortKeys = (_, value) => isObject(value)
    ? Object.fromEntries(Object.keys(value).sort().map(key => [key, value[key]]))
    : value;
  return JSON.stringify(left, sortKeys) === JSON.stringify(right, sortKeys);
}
