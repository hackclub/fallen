// The filter chips, in the order they show. Each project picks one.
export const CATEGORIES = {
  wearable: { en: 'Wearables', zh: '可穿戴' },
  keyboard: { en: 'Keyboards', zh: '键盘' },
  audio: { en: 'Music & sound', zh: '音乐与声音' },
  display: { en: 'Light & displays', zh: '灯光与屏幕' },
  robot: { en: 'Robots', zh: '机器人' },
  game: { en: 'Games', zh: '游戏' },
  tool: { en: 'Tools', zh: '工具' },
  art: { en: 'Art', zh: '艺术' },
  other: { en: 'Other', zh: '其他' },
} as const

export type Category = keyof typeof CATEGORIES
