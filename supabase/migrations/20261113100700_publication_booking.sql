-- The four booking tables join the PowerSync publication (specs/004 contracts, sync stream).
-- field_times is kept out by the sync config, not here.

alter publication powersync add table
  public.doctor_booking_settings,
  public.appointments,
  public.queue_tickets,
  public.queue_moves;
