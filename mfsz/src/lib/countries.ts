// Country names in both languages from the ISO code, through Node's ICU at build time, and the flag emoji.
const names = {
  en: new Intl.DisplayNames(['en'], { type: 'region' }),
  zh: new Intl.DisplayNames(['zh-Hans'], { type: 'region' }),
}

export const country = (code: string) => ({
  code,
  en: names.en.of(code) ?? code,
  zh: names.zh.of(code) ?? code,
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
}

export const SHENZHEN: [number, number] = [114.06, 22.54]
