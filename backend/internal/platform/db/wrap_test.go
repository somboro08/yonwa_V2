package db

import "testing"

func TestWrap(t *testing.T) {
	cases := map[string]string{
		"select 1":                               "P(select 1) t",
		"  Insert into x values (1) returning *": "with t as (  Insert into x values (1) returning *) Pt",
		"update x set a=1 returning *":           "with t as (update x set a=1 returning *) Pt",
		"with a as (select 1) select * from a":   "P(with a as (select 1) select * from a) t",
	}
	for in, want := range cases {
		if got := wrap("P", in); got != want {
			t.Errorf("wrap(%q) = %q, want %q", in, got, want)
		}
	}
}
