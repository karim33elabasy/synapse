-- The eight new synced tables join the PowerSync publication (specs/003 contracts, sync stream).
-- Only the tables a PC reads or writes; field_times is kept out by the sync config, not here.

alter publication powersync add table
  public.departments,
  public.catalog_items,
  public.item_prices,
  public.price_changes,
  public.doctors,
  public.doctor_services,
  public.doctor_schedules,
  public.doctor_periods;
