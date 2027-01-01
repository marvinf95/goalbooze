package service

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"sync"
	"time"

	"github.com/marvinf95/goalbooze/internal/model"
)

const (
	defaultAnthropicAPIURL = "https://api.anthropic.com/v1/messages"
	defaultClaudeModel     = "claude-haiku-5-5"

	// claudeMaxTokens leaves room for thinking, which counts towards the limit
	// and is on by default on current models.
	claudeMaxTokens = 8000
	// claudeMaxSearches caps the billed web searches per lineup.
	claudeMaxSearches = 3
	claudeMaxResumes  = 4
)

// ClaudeLineupProvider fetches lineups via the Anthropic Messages API using the
// server-side web_search tool, then a second (non-search) call to coerce the
// prose result into JSON when needed.
type ClaudeLineupProvider struct {
	apiKey     string
	model      string
	apiURL     string
	httpClient *http.Client
	mu         sync.Mutex // serialize calls so concurrent fetches don't hit rate limits
}

func NewClaudeLineupProvider(apiKey, model string) *ClaudeLineupProvider {
	if model == "" {
		model = defaultClaudeModel
	}
	return &ClaudeLineupProvider{
		apiKey:     apiKey,
		model:      model,
		apiURL:     defaultAnthropicAPIURL,
		httpClient: &http.Client{Timeout: 60 * time.Second},
	}
}

func (p *ClaudeLineupProvider) Name() string { return "claude" }

type claudeContentBlock struct {
	Type string `json:"type"`
	Text string `json:"text,omitempty"`
}

type claudeMsg struct {
	Role    string      `json:"role"`
	Content interface{} `json:"content"`
}

type claudeRequest struct {
	Model     string       `json:"model"`
	MaxTokens int          `json:"max_tokens"`
	Tools     []claudeTool `json:"tools,omitempty"`
	Messages  []claudeMsg  `json:"messages"`
}

type claudeTool struct {
	Type    string `json:"type"`
	Name    string `json:"name"`
	MaxUses int    `json:"max_uses,omitempty"`
}

type claudeResponse struct {
	// Content stays raw so a paused turn can be sent back byte-for-byte; search
	// results and thinking blocks carry fields the API verifies.
	Content    json.RawMessage `json:"content"`
	StopReason string          `json:"stop_reason"`
}

func (p *ClaudeLineupProvider) FetchLineup(event model.Event) ([]model.Athlete, []model.Athlete, error) {
	// Serialize Claude calls so concurrent lineup requests don't hit rate limits
	p.mu.Lock()
	defer p.mu.Unlock()

	// Step 1: web search — let Claude answer naturally, no forced JSON format
	lineupText, err := p.callClaude(lineupSearchPrompt(event))
	if err != nil {
		return nil, nil, err
	}
	if lineupText == "" {
		return nil, nil, fmt.Errorf("empty response from web search")
	}

	// Step 2: try to extract JSON directly; if Claude already returned it, we're done
	jsonStr := extractJSON(lineupText)
	if jsonStr == "" {
		// Claude returned prose — ask a second time to format as JSON (no web search)
		jsonStr, err = p.formatLineupAsJSON(lineupText, event.HomeTeam, event.AwayTeam)
		if err != nil {
			return nil, nil, fmt.Errorf("JSON formatting failed: %w", err)
		}
	}

	return parseLineupJSON(jsonStr, event)
}

// formatLineupAsJSON converts a prose lineup description to structured JSON via a
// simple (non-search) Claude call. Reliable because it's just reformatting known data.
func (p *ClaudeLineupProvider) formatLineupAsJSON(lineupText, homeTeam, awayTeam string) (string, error) {
	text, err := p.run(lineupFormatPrompt(lineupText, homeTeam, awayTeam), nil)
	if err != nil {
		return "", err
	}
	jsonStr := extractJSON(text)
	if jsonStr == "" {
		return "", fmt.Errorf("no JSON in formatting response")
	}
	return jsonStr, nil
}

func (p *ClaudeLineupProvider) callClaude(prompt string) (string, error) {
	return p.run(prompt, []claudeTool{{
		Type:    "web_search_20250305",
		Name:    "web_search",
		MaxUses: claudeMaxSearches,
	}})
}

// run sends one prompt and returns the text of the answer. Web search runs on
// Anthropic's side; a long search can pause the turn, which is resumed by
// sending the partial answer back unchanged.
func (p *ClaudeLineupProvider) run(prompt string, tools []claudeTool) (string, error) {
	messages := []claudeMsg{{Role: "user", Content: prompt}}
	var text string

	for attempt := 0; attempt <= claudeMaxResumes; attempt++ {
		resp, err := p.send(claudeRequest{
			Model:     p.model,
			MaxTokens: claudeMaxTokens,
			Tools:     tools,
			Messages:  messages,
		})
		if err != nil {
			return "", err
		}

		var blocks []claudeContentBlock
		if err := json.Unmarshal(resp.Content, &blocks); err != nil {
			return "", fmt.Errorf("failed to decode content: %w", err)
		}
		for _, block := range blocks {
			if block.Type == "text" {
				text += block.Text
			}
		}

		switch resp.StopReason {
		case "end_turn":
			return text, nil
		case "pause_turn":
			messages = append(messages, claudeMsg{Role: "assistant", Content: resp.Content})
		default:
			return "", fmt.Errorf("claude stopped early: %s", resp.StopReason)
		}
	}

	return "", fmt.Errorf("claude turn still paused after %d resumes", claudeMaxResumes)
}

func (p *ClaudeLineupProvider) send(reqData claudeRequest) (*claudeResponse, error) {
	body, err := json.Marshal(reqData)
	if err != nil {
		return nil, err
	}
	req, err := http.NewRequest(http.MethodPost, p.apiURL, bytes.NewReader(body))
	if err != nil {
		return nil, err
	}
	req.Header.Set("x-api-key", p.apiKey)
	req.Header.Set("anthropic-version", "2023-06-01")
	req.Header.Set("content-type", "application/json")

	resp, err := p.httpClient.Do(req)
	if err != nil {
		return nil, fmt.Errorf("http request failed: %w", err)
	}
	defer resp.Body.Close()

	respBody, err := io.ReadAll(resp.Body)
	if err != nil {
		return nil, fmt.Errorf("failed to read response: %w", err)
	}
	if resp.StatusCode != http.StatusOK {
		return nil, fmt.Errorf("claude API error %d: %s", resp.StatusCode, string(respBody))
	}

	var out claudeResponse
	if err := json.Unmarshal(respBody, &out); err != nil {
		return nil, fmt.Errorf("failed to decode response: %w", err)
	}
	return &out, nil
}
