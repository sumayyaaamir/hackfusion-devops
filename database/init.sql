CREATE TABLE IF NOT EXISTS teams (
    id          SERIAL PRIMARY KEY,
    name        VARCHAR(60)  NOT NULL,
    lead_email  VARCHAR(254) NOT NULL,
    track       VARCHAR(40)  NOT NULL,
    members     SMALLINT     NOT NULL CHECK (members BETWEEN 1 AND 5),
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- "CloudBuilders" and "cloudbuilders" count as the same team.
CREATE UNIQUE INDEX IF NOT EXISTS teams_name_unique ON teams (lower(name));
