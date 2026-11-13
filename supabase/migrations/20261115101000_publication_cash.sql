-- The cash tables join the PowerSync publication (specs/006 contracts). field_times is kept out by the
-- sync config, not here.

alter publication powersync add table
  public.cash_accounts,
  public.cash_days,
  public.cash_day_closings,
  public.cash_transfers;
