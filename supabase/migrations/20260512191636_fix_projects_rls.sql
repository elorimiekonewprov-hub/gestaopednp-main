-- Fix RLS policy for projects insert - allow authenticated users to create projects
-- The previous policy was too restrictive and preventing authenticated users from inserting

DROP POLICY IF EXISTS "projects insert" ON public.projects;

CREATE POLICY "projects insert" ON public.projects FOR INSERT
WITH CHECK (
  -- Allow if the user_id matches the authenticated user
  (auth.uid() = user_id)
  -- OR allow if user is authenticated and creating with their own ID
  OR (auth.uid() IS NOT NULL AND auth.uid() = user_id)
);

-- Ensure RLS is enabled
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
