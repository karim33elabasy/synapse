// Clinical designs (spec 026). Library agents: add one file per design next to these and list it here.
import type { Design } from "../types.ts";
import { hero } from "./hero.ts";
import { services } from "./services.ts";
import { doctors } from "./doctors.ts";
export { home } from "./home.ts";

export const DESIGNS: Design[] = [hero, services, doctors];
