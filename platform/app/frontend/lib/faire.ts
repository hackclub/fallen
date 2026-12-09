// The Maker Faire entry editor (FaireEntries/Show): category names as mfsz.hackclub.com shows them, and countries.

export const CATEGORY_NAMES: Record<string, { en: string; zh: string }> = {
  wearable: { en: 'Wearables', zh: '可穿戴' },
  keyboard: { en: 'Keyboards', zh: '键盘' },
  audio: { en: 'Music & sound', zh: '音乐与声音' },
  display: { en: 'Light & displays', zh: '灯光与屏幕' },
  robot: { en: 'Robots', zh: '机器人' },
  game: { en: 'Games', zh: '游戏' },
  tool: { en: 'Tools', zh: '工具' },
  art: { en: 'Art', zh: '艺术' },
  other: { en: 'Other', zh: '其他' },
}

// ISO 3166 country codes; names come from the browser, in English and Chinese.
const CODES =
  'AD AE AF AG AL AM AO AR AT AU AZ BA BB BD BE BF BG BH BI BJ BN BO BR BS BT BW BY BZ CA CD CF CG CH CI CL CM CN CO CR CU CV CY CZ DE DJ DK DM DO DZ EC EE EG ER ES ET FI FJ FM FR GA GB GD GE GH GM GN GQ GR GT GW GY HK HN HR HT HU ID IE IL IN IQ IR IS IT JM JO JP KE KG KH KI KM KN KP KR KW KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MG MH MK ML MM MN MO MR MT MU MV MW MX MY MZ NA NE NG NI NL NO NP NR NZ OM PA PE PG PH PK PL PR PS PT PW PY QA RO RS RU RW SA SB SC SD SE SG SI SK SL SM SN SO SR SS ST SV SY SZ TD TG TH TJ TL TM TN TO TR TT TV TW TZ UA UG US UY UZ VA VC VE VN VU WS XK YE ZA ZM ZW'.split(
    ' ',
  )

const english = new Intl.DisplayNames(['en'], { type: 'region' })
const chinese = new Intl.DisplayNames(['zh-Hans'], { type: 'region' })

// ICU's formal names for a few places give way to the ones people say, as on mfsz (mfsz/src/lib/country-names.json).
const SHORTER: Record<string, { en: string; zh: string }> = {
  HK: { en: 'Hong Kong', zh: '香港' },
  MO: { en: 'Macau', zh: '澳门' },
}

export const COUNTRIES = CODES.map((code) => ({
  code,
  en: SHORTER[code]?.en ?? english.of(code) ?? code,
})).sort((a, b) => a.en.localeCompare(b.en))

export const countryName = (code: string, lang: 'en' | 'zh') =>
  code ? (SHORTER[code]?.[lang] ?? (lang === 'en' ? english : chinese).of(code) ?? code) : ''

export const flag = (code: string) =>
  code ? String.fromCodePoint(...[...code.toUpperCase()].map((c) => 0x1f1a5 + c.charCodeAt(0))) : ''
