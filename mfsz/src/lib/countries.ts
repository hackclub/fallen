import shorter from './country-names.json'

// Country names in both languages from the ISO code, through Node's ICU at build time, and the flag emoji. ICU's
// formal names for a few places (中国香港特别行政区) give way to the ones people say (country-names.json).
const names = {
  en: new Intl.DisplayNames(['en'], { type: 'region' }),
  zh: new Intl.DisplayNames(['zh-Hans'], { type: 'region' }),
}

export const country = (code: string) => ({
  code,
  en: (shorter as Record<string, { en: string; zh: string }>)[code]?.en ?? names.en.of(code) ?? code,
  zh: (shorter as Record<string, { en: string; zh: string }>)[code]?.zh ?? names.zh.of(code) ?? code,
  flag: String.fromCodePoint(...[...code.toUpperCase()].map((c) => 0x1f1a5 + c.charCodeAt(0))),
})

// Rough centre of each country the makers come from, [longitude, latitude], for the map's lines. A country missing
// here still shows in the list, just without a line; add it when the build warns.
export const CENTROIDS: Record<string, [number, number]> = {
  AE: [54, 24], AR: [-64, -34], AT: [14.5, 47.5], AU: [134, -25], BD: [90, 24], BE: [4.5, 50.6], BG: [25, 42.7],
  BR: [-51, -10], CA: [-100, 56], CH: [8.2, 46.8], CL: [-71, -33], CN: [104, 35], CO: [-74, 4], CZ: [15.5, 49.8],
  DE: [10.4, 51.2], DK: [9.5, 56], EG: [30, 26.8], ES: [-3.7, 40.4], FI: [26, 64], FR: [2.3, 46.6], GB: [-2, 53.5],
  GH: [-1, 7.9], GR: [22, 39], HK: [114.2, 22.3], HU: [19.5, 47.2], ID: [117, -2.5], IE: [-8, 53.2], IL: [35, 31.4],
  IN: [79, 22], IT: [12.5, 42.8], JP: [138.3, 36.2], KE: [37.9, 0.2], KR: [127.8, 36.4], LK: [80.7, 7.9],
  MA: [-7, 31.8], MX: [-102, 23.6], MY: [102, 4.2], NG: [8.7, 9.1], NL: [5.3, 52.1], NO: [9, 61], NP: [84, 28.4],
  NZ: [172, -41.5], PE: [-75, -9.2], PH: [122, 12.9], PK: [69.3, 30.4], PL: [19.1, 52], PT: [-8.2, 39.6],
  RO: [25, 45.9], RS: [20.9, 44], SA: [45, 24], SE: [15, 62], SG: [103.8, 1.35], TH: [101, 15.9], TR: [35.2, 39],
  TW: [121, 23.7], UA: [31.2, 48.4], US: [-98, 39], VN: [106, 16], ZA: [25, -29],
  KZ: [67, 48], UZ: [64, 41.4], KG: [74.8, 41.2], TJ: [71.3, 38.9], TM: [59.6, 39], MN: [103.8, 46.9],
  AZ: [47.6, 40.1], GE: [43.4, 42.3], AM: [45, 40.1], IR: [53.7, 32.4], IQ: [43.7, 33.2], JO: [36.2, 30.6],
  LB: [35.9, 33.9], QA: [51.2, 25.4], KW: [47.5, 29.3], OM: [57.5, 21.5], BH: [50.6, 26], KH: [104.9, 12.6],
  MM: [96, 21.9], LA: [102.5, 19.9], BN: [114.7, 4.5], MO: [113.5, 22.2], EE: [25, 58.6], LV: [24.6, 56.9],
  LT: [23.9, 55.2], SK: [19.7, 48.7], SI: [15, 46.2], HR: [15.2, 45.1], BA: [17.7, 43.9], BY: [27.9, 53.7],
  MD: [28.4, 47.4], IS: [-19, 64.9], LU: [6.1, 49.8], MT: [14.4, 35.9], CY: [33.4, 35.1], DZ: [1.7, 28],
  TN: [9.5, 33.9], ET: [40.5, 9.1], TZ: [34.9, -6.4], UG: [32.3, 1.4], RW: [29.9, -1.9], CM: [12.4, 7.4],
  SN: [-14.5, 14.5], CI: [-5.5, 7.5], ZW: [29.2, -19], ZM: [27.8, -13.1], EC: [-78.2, -1.8],
  VE: [-66.6, 6.4], UY: [-55.8, -32.5], PY: [-58.4, -23.4], BO: [-63.6, -16.3], CR: [-84, 9.7],
  PA: [-80.8, 8.5], GT: [-90.2, 15.8], DO: [-70.2, 18.7], JM: [-77.3, 18.1], PR: [-66.6, 18.2],
}

export const SHENZHEN: [number, number] = [114.06, 22.54]
