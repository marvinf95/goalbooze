package handler

import (
	"database/sql"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	_ "modernc.org/sqlite"

	"github.com/marvinf95/goalbooze/internal/model"
	"github.com/marvinf95/goalbooze/internal/repository"
	"github.com/marvinf95/goalbooze/internal/service"
)

func newTestHandler(t *testing.T) *GameHandler {
	t.Helper()
	db, err := sql.Open("sqlite", ":memory:")
	if err != nil {
		t.Fatal(err)
	}
	db.SetMaxOpenConns(1)
	t.Cleanup(func() { db.Close() })
	if err := repository.RunMigrations(db); err != nil {
		t.Fatal(err)
	}
	lineups := service.NewAILineupService(nil, repository.NewLineupCacheRepository(db), repository.NewSquadRepository(db))
	return NewGameHandler(repository.NewGameRepository(db), service.NewAssignmentService(), lineups)
}

func post(h *GameHandler, body string) *httptest.ResponseRecorder {
	rec := httptest.NewRecorder()
	h.CreateGame(rec, httptest.NewRequest(http.MethodPost, "/api/v1/games", strings.NewReader(body)))
	return rec
}

func TestCreateGame_UsesPartialLineup(t *testing.T) {
	rec := post(newTestHandler(t), `{"players":[{"name":" Max "}],"events":[{"id":7,"home_team":"Rot","away_team":"Blau",
		"home_lineup":[{"name":"Anna"}],"away_lineup":[{"name":"Ben"}]}]}`)
	if rec.Code != http.StatusCreated {
		t.Fatalf("status %d: %s", rec.Code, rec.Body)
	}
	var game model.Game
	if err := json.Unmarshal(rec.Body.Bytes(), &game); err != nil {
		t.Fatal(err)
	}
	if game.Players[0].Name != "Max" {
		t.Errorf("name not trimmed: %q", game.Players[0].Name)
	}
	if len(game.Assignments) != 2 || game.Assignments[0].AthleteName != "Anna" || game.Assignments[1].AthleteName != "Ben" {
		t.Errorf("selection ignored: %+v", game.Assignments)
	}
}

func TestCreateGame_RejectsInvalidInput(t *testing.T) {
	event := `"events":[{"id":7,"home_team":"Rot","away_team":"Blau","home_lineup":[{"name":"A"}],"away_lineup":[{"name":"B"}]}]`
	cases := map[string]string{
		"blank name":     `{"players":[{"name":"  "}],` + event + `}`,
		"duplicate name": `{"players":[{"name":"Max"},{"name":"Max "}],` + event + `}`,
		"long name":      `{"players":[{"name":"` + strings.Repeat("x", 61) + `"}],` + event + `}`,
		"oversized body": `{"players":[{"name":"` + strings.Repeat("x", 2<<20) + `"}],` + event + `}`,
		"no players":     `{"players":[],` + event + `}`,
	}
	for name, body := range cases {
		if rec := post(newTestHandler(t), body); rec.Code != http.StatusBadRequest {
			t.Errorf("%s: status %d", name, rec.Code)
		}
	}
}
