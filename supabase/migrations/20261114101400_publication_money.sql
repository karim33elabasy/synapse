-- The money tables join the PowerSync publication (specs/005 contracts, sync stream).
-- field_times is kept out by the sync config, not here.

alter publication powersync add table
  public.payment_methods,
  public.visits,
  public.visit_items,
  public.invoices,
  public.invoice_lines,
  public.invoice_voids,
  public.payments,
  public.review_flags;
