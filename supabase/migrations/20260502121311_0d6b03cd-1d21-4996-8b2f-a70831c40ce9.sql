-- Projects
CREATE TABLE public.projects (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  owner TEXT NOT NULL DEFAULT '',
  start_date DATE NOT NULL,
  end_date DATE NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Phases
CREATE TABLE public.phases (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  project_id UUID NOT NULL REFERENCES public.projects(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  color SMALLINT NOT NULL DEFAULT 1,
  position INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Actions
CREATE TABLE public.actions (
  id UUID NOT NULL DEFAULT gen_random_uuid() PRIMARY KEY,
  phase_id UUID NOT NULL REFERENCES public.phases(id) ON DELETE CASCADE,
  name TEXT NOT NULL DEFAULT '',
  responsible TEXT NOT NULL DEFAULT '',
  start_date DATE,
  end_date DATE,
  status TEXT NOT NULL DEFAULT 'pending',
  position INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX idx_projects_user ON public.projects(user_id);
CREATE INDEX idx_phases_project ON public.phases(project_id);
CREATE INDEX idx_actions_phase ON public.actions(phase_id);

-- Updated_at trigger
CREATE OR REPLACE FUNCTION public.touch_updated_at()
RETURNS TRIGGER AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END;
$$ LANGUAGE plpgsql SET search_path = public;

CREATE TRIGGER trg_projects_updated
BEFORE UPDATE ON public.projects
FOR EACH ROW EXECUTE FUNCTION public.touch_updated_at();

-- RLS
ALTER TABLE public.projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.phases ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.actions ENABLE ROW LEVEL SECURITY;

-- Projects policies
CREATE POLICY "own projects select" ON public.projects FOR SELECT USING (auth.uid() = user_id);
CREATE POLICY "own projects insert" ON public.projects FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "own projects update" ON public.projects FOR UPDATE USING (auth.uid() = user_id);
CREATE POLICY "own projects delete" ON public.projects FOR DELETE USING (auth.uid() = user_id);

-- Phases policies (via parent project ownership)
CREATE POLICY "own phases select" ON public.phases FOR SELECT
  USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid()));
CREATE POLICY "own phases insert" ON public.phases FOR INSERT
  WITH CHECK (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid()));
CREATE POLICY "own phases update" ON public.phases FOR UPDATE
  USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid()));
CREATE POLICY "own phases delete" ON public.phases FOR DELETE
  USING (EXISTS (SELECT 1 FROM public.projects p WHERE p.id = project_id AND p.user_id = auth.uid()));

-- Actions policies (via phase -> project ownership)
CREATE POLICY "own actions select" ON public.actions FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM public.phases ph JOIN public.projects p ON p.id = ph.project_id
    WHERE ph.id = phase_id AND p.user_id = auth.uid()
  ));
CREATE POLICY "own actions insert" ON public.actions FOR INSERT
  WITH CHECK (EXISTS (
    SELECT 1 FROM public.phases ph JOIN public.projects p ON p.id = ph.project_id
    WHERE ph.id = phase_id AND p.user_id = auth.uid()
  ));
CREATE POLICY "own actions update" ON public.actions FOR UPDATE
  USING (EXISTS (
    SELECT 1 FROM public.phases ph JOIN public.projects p ON p.id = ph.project_id
    WHERE ph.id = phase_id AND p.user_id = auth.uid()
  ));
CREATE POLICY "own actions delete" ON public.actions FOR DELETE
  USING (EXISTS (
    SELECT 1 FROM public.phases ph JOIN public.projects p ON p.id = ph.project_id
    WHERE ph.id = phase_id AND p.user_id = auth.uid()
  ));