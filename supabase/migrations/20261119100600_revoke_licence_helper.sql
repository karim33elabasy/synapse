-- Internal helper: nothing outside the database calls it, and it takes any org id.
revoke execute on function public._licence_can_write(uuid, timestamptz) from public, anon, authenticated;
