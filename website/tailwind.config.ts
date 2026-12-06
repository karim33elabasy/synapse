import type { Config } from 'tailwindcss';

export default {
  content: ['./src/**/*.{ts,tsx}'],
  theme: {
    container: { center: true, padding: { DEFAULT: '1.25rem', md: '2rem' }, screens: { xl: '1200px' } },
    extend: {
      colors: {
        ink: { 950: '#04060E', 900: '#0A0D19', 850: '#0E1222', 800: '#12172A', 700: '#1B2138' },
        fg: { DEFAULT: '#F4F5FB', 2: '#ABB0C6', 3: '#7C829C' },
        brand: { 300: '#FF9AA4', 400: '#FF4D5E', 500: '#EE1B2E', 600: '#C8102E', 700: '#8E0A1F' },
        navy: { 300: '#A9BCFF', 400: '#7393FF', 500: '#4F74FF', 600: '#2D4FD6', 800: '#0C1D55', 900: '#06215F' },
        mint: { 400: '#34E39A' },
        amber: { 400: '#FFC857' },
        rose: { 400: '#FF6B81' },
      },
      fontFamily: {
        sans: ['var(--font-latin)', 'var(--font-arabic)', 'system-ui', 'sans-serif'],
        display: ['var(--font-display)', 'var(--font-arabic)', 'system-ui', 'sans-serif'],
        logo: ['var(--font-logo)', 'sans-serif'],
        mono: ['var(--font-mono)', 'ui-monospace', 'monospace'],
      },
      borderColor: { line: 'rgba(255,255,255,0.07)', 'line-strong': 'rgba(255,255,255,0.12)' },
      boxShadow: {
        'inner-hl': 'inset 0 1px 0 0 rgba(255,255,255,0.06)',
        'glow-brand': '0 0 0 1px rgba(255,77,94,.45), 0 10px 36px -10px rgba(238,27,46,.75)',
      },
      transitionTimingFunction: { out: 'cubic-bezier(0.22, 1, 0.36, 1)' },
      keyframes: {
        marquee: { from: { transform: 'translateX(0)' }, to: { transform: 'translateX(-50%)' } },
        'pulse-ring': { '0%': { transform: 'scale(.8)', opacity: '.8' }, '100%': { transform: 'scale(2.4)', opacity: '0' } },
        shimmer: { from: { backgroundPosition: '200% 0' }, to: { backgroundPosition: '-200% 0' } },
      },
      animation: {
        marquee: 'marquee 40s linear infinite',
        'pulse-ring': 'pulse-ring 2s cubic-bezier(0.22,1,0.36,1) infinite',
        shimmer: 'shimmer 6s linear infinite',
      },
    },
  },
  plugins: [],
} satisfies Config;
