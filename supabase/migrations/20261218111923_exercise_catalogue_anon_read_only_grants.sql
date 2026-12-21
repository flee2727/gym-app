-- Make the public exercise catalogue explicitly read-only for anonymous clients.
-- Supabase default table grants can otherwise leave write privileges on newly-created tables.
REVOKE ALL PRIVILEGES ON TABLE public.exercises FROM PUBLIC, anon;
GRANT SELECT ON TABLE public.exercises TO anon;

-- RLS remains enabled; authenticated app roles retain their existing permissions.
