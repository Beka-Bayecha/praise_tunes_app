GRANT SELECT ON TABLE public.songs TO anon, authenticated;

ALTER TABLE public.songs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can read published songs" ON public.songs;
CREATE POLICY "Public can read published songs"
ON public.songs
FOR SELECT
TO anon, authenticated
USING (is_published = true);

GRANT SELECT (id, name) ON TABLE public.artists TO anon, authenticated;

ALTER TABLE public.artists ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Public can read artist names" ON public.artists;
CREATE POLICY "Public can read artist names"
ON public.artists
FOR SELECT
TO anon, authenticated
USING (true);

GRANT SELECT ON TABLE storage.objects TO anon, authenticated;

DROP POLICY IF EXISTS "Public can stream published song audio"
ON storage.objects;
CREATE POLICY "Public can stream published song audio"
ON storage.objects
FOR SELECT
TO anon, authenticated
USING (
  bucket_id = 'music'
  AND EXISTS (
    SELECT 1
    FROM public.songs
    WHERE public.songs.audio_path = storage.objects.name
      AND public.songs.is_published = true
  )
);
