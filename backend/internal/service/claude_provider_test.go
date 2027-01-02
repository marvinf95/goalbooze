package service

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/marvinf95/goalbooze/internal/model"
)

func newTestClaude(t *testing.T, replies ...string) (*ClaudeLineupProvider, *[]string) {
	t.Helper()
	var bodies []string
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var raw json.RawMessage
		if err := json.NewDecoder(r.Body).Decode(&raw); err != nil {
			t.Errorf("bad request body: %v", err)
		}
		if len(bodies) >= len(replies) {
			t.Fatalf("unexpected request %d", len(bodies)+1)
		}
		bodies = append(bodies, string(raw))
		fmt.Fprint(w, replies[len(bodies)-1])
	}))
	t.Cleanup(srv.Close)
	p := NewClaudeLineupProvider("key", "")
	p.apiURL = srv.URL
	return p, &bodies
}

func claudeReply(stop, content string) string {
	return fmt.Sprintf(`{"stop_reason":%q,"content":%s}`, stop, content)
}

func textBlock(s string) string {
	b, _ := json.Marshal(s)
	return `{"type":"text","text":` + string(b) + `}`
}

func TestClaudeProvider_SkipsThinkingBlocks(t *testing.T) {
	p, _ := newTestClaude(t, claudeReply("end_turn",
		`[{"type":"thinking","thinking":"","signature":"s"},`+textBlock(lineupJSON(11, 11))+`]`))
	home, away, err := p.FetchLineup(model.Event{ID: 1, HomeTeam: "H", AwayTeam: "A", Date: time.Now()})
	if err != nil || len(home) != 11 || len(away) != 11 {
		t.Fatalf("got %d+%d, err %v", len(home), len(away), err)
	}
}

func TestClaudeProvider_ResumesPausedTurnUnchanged(t *testing.T) {
	paused := `[{"type":"server_tool_use","id":"srv_1","name":"web_search","input":{"query":"x"}},{"type":"web_search_tool_result","tool_use_id":"srv_1","content":[{"type":"web_search_result","encrypted_content":"abc"}]}]`
	p, bodies := newTestClaude(t,
		claudeReply("pause_turn", paused),
		claudeReply("end_turn", "["+textBlock(lineupJSON(11, 11))+"]"))
	if _, _, err := p.FetchLineup(model.Event{ID: 1, Date: time.Now()}); err != nil {
		t.Fatal(err)
	}
	if !strings.Contains((*bodies)[1], paused) {
		t.Errorf("paused content was not returned unchanged: %s", (*bodies)[1])
	}
}

func TestClaudeProvider_RejectsTruncatedAndRefused(t *testing.T) {
	for _, stop := range []string{"max_tokens", "refusal"} {
		p, _ := newTestClaude(t, claudeReply(stop, "["+textBlock("partial")+"]"))
		if _, _, err := p.FetchLineup(model.Event{ID: 1, Date: time.Now()}); err == nil {
			t.Errorf("%s: expected error", stop)
		}
	}
}
