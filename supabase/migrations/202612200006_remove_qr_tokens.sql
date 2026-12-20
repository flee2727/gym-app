-- Remove unused QR token table after retiring the QR check-in flow.
-- Manual reception check-in/check-out (checkins table + reception_checkin/reception_checkout RPCs) remains active.
begin;

drop table if exists public.qr_tokens;

commit;
