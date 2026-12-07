import { IBM_Plex_Sans_Arabic, Onest } from 'next/font/google';

export const onest = Onest({ subsets: ['latin'], weight: ['400', '500', '600'], variable: '--font-onest', display: 'swap' });
export const arabic = IBM_Plex_Sans_Arabic({ subsets: ['arabic'], weight: ['400', '500', '600'], variable: '--font-arabic', display: 'swap' });

export const fontVars = [onest.variable, arabic.variable].join(' ');
