-- WARNING: This schema is for context only and is not meant to be run.
-- Table order and constraints may not be valid for execution.

CREATE TABLE public.profiles (
  id uuid NOT NULL,
  email text,
  full_name text,
  role text NOT NULL DEFAULT 'student'::text CHECK (role = ANY (ARRAY['student'::text, 'admin'::text])),
  CONSTRAINT profiles_pkey PRIMARY KEY (id),
  CONSTRAINT profiles_id_fkey FOREIGN KEY (id) REFERENCES auth.users(id)
);
CREATE TABLE public.reports (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  student_id uuid NOT NULL DEFAULT auth.uid(),
  student_name text,
  building text NOT NULL,
  room_type text NOT NULL,
  room_number text NOT NULL,
  problem_type text NOT NULL,
  description text NOT NULL,
  urgent boolean NOT NULL DEFAULT false,
  photos jsonb NOT NULL DEFAULT '[]'::jsonb,
  status text NOT NULL DEFAULT 'pending'::text CHECK (status = ANY (ARRAY['pending'::text, 'in_progress'::text, 'resolved'::text])),
  staff text,
  estimate text,
  note text,
  fix_photo text,
  history jsonb NOT NULL DEFAULT '[]'::jsonb,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  resolved_at timestamp with time zone,
  CONSTRAINT reports_pkey PRIMARY KEY (id),
  CONSTRAINT reports_student_id_fkey FOREIGN KEY (student_id) REFERENCES public.profiles(id)
);
CREATE TABLE public.confirmations (
  id uuid NOT NULL DEFAULT gen_random_uuid(),
  report_id uuid NOT NULL,
  student_id uuid NOT NULL DEFAULT auth.uid(),
  comment text,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT confirmations_pkey PRIMARY KEY (id),
  CONSTRAINT confirmations_report_id_fkey FOREIGN KEY (report_id) REFERENCES public.reports(id),
  CONSTRAINT confirmations_student_id_fkey FOREIGN KEY (student_id) REFERENCES public.profiles(id)
);
create view fix_comments as  SELECT c.report_id,
    c.comment
   FROM (confirmations c
     JOIN reports r ON ((r.id = c.report_id)))
  WHERE (r.status = 'resolved'::text);
create view best_fixes as  SELECT r.id,
    r.problem_type,
    r.building,
    r.room_type,
    r.room_number,
    r.fix_photo,
    r.resolved_at,
    (count(c.id))::integer AS likes
   FROM (reports r
     LEFT JOIN confirmations c ON ((c.report_id = r.id)))
  WHERE (r.status = 'resolved'::text)
  GROUP BY r.id
  ORDER BY ((count(c.id))::integer) DESC, r.resolved_at DESC;
create policy "confirm own resolved report" on confirmations for INSERT using (true) with check (((student_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM reports r
  WHERE ((r.id = confirmations.report_id) AND (r.student_id = auth.uid()) AND (r.status = 'resolved'::text))))));
create policy "read confirmations" on confirmations for SELECT using (((student_id = auth.uid()) OR is_admin()));
create policy "read own profile" on profiles for SELECT using (((id = auth.uid()) OR is_admin()));
create policy "admins update reports" on reports for UPDATE using (is_admin()) with check (is_admin());
create policy "read reports" on reports for SELECT using (((student_id = auth.uid()) OR is_admin()));
create policy "students add reports" on reports for INSERT using (true) with check (((student_id = auth.uid()) AND (status = 'pending'::text)));