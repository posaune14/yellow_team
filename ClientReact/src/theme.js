import { createTheme } from '@mantine/core'

export const theme = createTheme({
  primaryColor: 'brown',
  primaryShade: 7,
  colors: {
    brown: ['#fbf6ef', '#f3e8da', '#e8d8c4', '#d9bfa5', '#c9ab8f', '#b0896a', '#94694a', '#7a5136', '#5c3b26', '#33241a'],
  },
  black: '#3a2a1f',
  fontFamily: "'Nunito Sans', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif",
  headings: { fontFamily: "'Fraunces', Georgia, 'Times New Roman', serif", fontWeight: '600' },
  defaultRadius: 'md',
})
