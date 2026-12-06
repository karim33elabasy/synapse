import { IBM_Plex_Sans_Arabic, Inter, Inter_Tight, JetBrains_Mono, Montserrat } from 'next/font/google';

export const latin = Inter({ subsets: ['latin'], variable: '--font-latin', display: 'swap' });
export const display = Inter_Tight({ subsets: ['latin'], weight: ['500', '600', '700'], variable: '--font-display', display: 'swap' });
export const arabic = IBM_Plex_Sans_Arabic({ subsets: ['arabic'], weight: ['300', '400', '500', '600', '700'], variable: '--font-arabic', display: 'swap' });
export const mono = JetBrains_Mono({ subsets: ['latin'], weight: ['400', '500'], variable: '--font-mono', display: 'swap' });
export const logo = Montserrat({ subsets: ['latin'], weight: ['600', '700'], variable: '--font-logo', display: 'swap' });

export const fontVars = [latin.variable, display.variable, arabic.variable, mono.variable, logo.variable].join(' ');
