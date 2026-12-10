import { IBM_Plex_Sans_Arabic, Inter, Inter_Tight, JetBrains_Mono } from 'next/font/google';

export const display = Inter_Tight({ subsets: ['latin'], weight: ['500', '600', '700', '800'], variable: '--nf-display', display: 'swap' });
export const inter = Inter({ subsets: ['latin'], variable: '--nf-inter', display: 'swap' });
export const mono = JetBrains_Mono({ subsets: ['latin'], weight: ['400', '500'], variable: '--nf-mono', display: 'swap' });
export const arabic = IBM_Plex_Sans_Arabic({ subsets: ['arabic'], weight: ['400', '500', '600'], variable: '--nf-arabic', display: 'swap' });

export const fontVars = [display.variable, inter.variable, mono.variable, arabic.variable].join(' ');
