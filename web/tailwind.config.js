/** @type {import('tailwindcss').Config} */
// Lucky7 web: the same board-game brand as the app (paper board, game red, ink outlines,
// money mint, coin gold), laid out for big screens. Colours are CSS variables (light/dark).
const v = (name) => `rgb(var(--${name}) / <alpha-value>)`;

export default {
  content: ['./index.html', './src/**/*.{ts,tsx}'],
  darkMode: 'class',
  theme: {
    extend: {
      fontFamily: {
        sans: ['Lato', 'system-ui', 'sans-serif'],
      },
      colors: {
        paper: v('paper'),
        card: v('card'),
        sunken: v('sunken'),
        ink: v('ink'),
        line: v('line'),
        muted: v('muted'),
        faint: v('faint'),
        brand: v('brand'),
        primary: v('primary'),
        'on-primary': v('on-primary'),
        mint: v('mint'),
        gold: v('gold'),
        sky: v('sky'),
        income: v('income'),
        expense: v('expense'),
        warn: v('warn'),
        ok: v('ok'),
        hero: v('hero'),
        'hero-2': v('hero-2'),
      },
      boxShadow: {
        tile: '3px 4px 0 0 rgb(var(--shadow))',
        'tile-sm': '2px 2px 0 0 rgb(var(--shadow))',
        'tile-lg': '5px 6px 0 0 rgb(var(--shadow))',
      },
      borderRadius: {
        tile: '14px',
      },
      keyframes: {
        rise: {
          from: { opacity: '0', transform: 'translateY(10px)' },
          to: { opacity: '1', transform: 'none' },
        },
        drop: {
          '0%': { opacity: '0', transform: 'translateY(-24px) rotate(-8deg)' },
          '70%': { opacity: '1', transform: 'translateY(3px) rotate(2deg)' },
          '100%': { transform: 'none' },
        },
        slide: {
          from: { opacity: '0.4', transform: 'translateX(32px)' },
          to: { opacity: '1', transform: 'none' },
        },
        roll: {
          '0%': { transform: 'rotate(0deg)' },
          '100%': { transform: 'rotate(360deg)' },
        },
      },
      animation: {
        rise: 'rise .35s cubic-bezier(.2,.8,.2,1) both',
        drop: 'drop .7s cubic-bezier(.2,.8,.2,1) both',
        roll: 'roll 1s linear infinite',
        slide: 'slide .25s cubic-bezier(.2,.8,.2,1) both',
      },
    },
  },
  plugins: [],
};
