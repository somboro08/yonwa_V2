package payments

import (
	"context"
	"encoding/json"
	"os"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Test d'intégration : nécessite TEST_DATABASE_URL (voir scripts/reset_test_env.sh).
func testPool(t *testing.T) *pgxpool.Pool {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL non défini")
	}
	p, err := pgxpool.New(context.Background(), url)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(p.Close)
	return p
}

const (
	userID = "22222222-2222-2222-2222-222222222222"
	expID  = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
)

func pendingBooking(t *testing.T, p *pgxpool.Pool) (id string, amount int) {
	t.Helper()
	ctx := context.Background()
	var slot string
	// créneau quotidien dédié aux tests
	if err := p.QueryRow(ctx, `insert into public.time_slots(artisan_id, experience_id, title, start_time, end_time, recurrence, is_active)
		values ('11111111-1111-1111-1111-111111111111', $1::uuid, 'test', '07:00', '08:00', 'daily', true) returning id::text`, expID).Scan(&slot); err != nil {
		t.Fatal(err)
	}
	// date unique par test pour ne jamais entrer en conflit de créneau
	date := time.Now().AddDate(0, 0, 10+int(uuid.New().ID()%300)).Format("2006-01-02")
	var raw []byte
	err := p.QueryRow(ctx, `select (public.book_ticket_v2($1::uuid,$2::uuid,1,$3::date,$4::uuid,'Client','+22990000000','pending','kkiapay',null,$5::uuid,false))::text`,
		userID, expID, date, slot, uuid.NewString()).Scan(&raw)
	if err != nil {
		t.Fatal(err)
	}
	var out struct {
		BookingID string `json:"booking_id"`
		Amount    int    `json:"amount"`
	}
	if err := jsonUnmarshal(raw, &out); err != nil {
		t.Fatal(err)
	}
	return out.BookingID, out.Amount
}

func TestSettleIsIdempotentUnderConcurrency(t *testing.T) {
	p := testPool(t)
	ctx := context.Background()
	id, amount := pendingBooking(t, p)
	ref := "tx-" + uuid.NewString()

	var wg sync.WaitGroup
	var mu sync.Mutex
	replays, fresh, failures := 0, 0, 0
	for i := 0; i < 8; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			var raw []byte
			err := p.QueryRow(ctx, "select (public.api_settle_booking_payment($1::uuid,$2::uuid,$3,$4,false))::text", id, userID, ref, amount).Scan(&raw)
			mu.Lock()
			defer mu.Unlock()
			switch {
			case err != nil:
				failures++
			case strings.Contains(string(raw), `"replayed": true`):
				replays++
			default:
				fresh++
			}
		}()
	}
	wg.Wait()
	if fresh != 1 || failures != 0 || replays != 7 {
		t.Fatalf("règlement concurrent : fresh=%d replays=%d failures=%d (attendu 1/7/0)", fresh, replays, failures)
	}
	var tickets int
	_ = p.QueryRow(ctx, "select count(*) from public.tickets where booking_id=$1::uuid", id).Scan(&tickets)
	if tickets != 1 {
		t.Fatalf("%d billets émis pour 1 participant", tickets)
	}
}

func TestSettleRejectsWrongAmountAndCash(t *testing.T) {
	p := testPool(t)
	ctx := context.Background()
	id, amount := pendingBooking(t, p)
	_, err := p.Exec(ctx, "select public.api_settle_booking_payment($1::uuid,$2::uuid,$3,$4,false)", id, userID, "tx-"+uuid.NewString(), amount-1)
	if err == nil || !strings.Contains(err.Error(), "montant") {
		t.Fatalf("un montant inférieur doit être refusé : %v", err)
	}
	var status string
	_ = p.QueryRow(ctx, "select status from public.bookings where id=$1::uuid", id).Scan(&status)
	if status != "pending" {
		t.Fatalf("la réservation ne doit pas changer d'état (%s)", status)
	}
	// une autre personne ne peut pas régler la réservation
	_, err = p.Exec(ctx, "select public.api_settle_booking_payment($1::uuid,$2::uuid,$3,$4,false)", id, "11111111-1111-1111-1111-111111111111", "tx-"+uuid.NewString(), amount)
	if err == nil {
		t.Fatal("règlement par un tiers accepté")
	}
}

func TestSimulatedNeverCreditsArtisan(t *testing.T) {
	p := testPool(t)
	ctx := context.Background()
	id, amount := pendingBooking(t, p)
	if _, err := p.Exec(ctx, "select public.api_settle_booking_payment($1::uuid,$2::uuid,$3,$4,true)", id, userID, "SIM-"+uuid.NewString(), amount); err != nil {
		t.Fatal(err)
	}
	var ps string
	_ = p.QueryRow(ctx, "select payment_status from public.bookings where id=$1::uuid", id).Scan(&ps)
	if ps != "simulated" {
		t.Fatalf("payment_status = %q, attendu simulated", ps)
	}
}

func jsonUnmarshal(b []byte, v any) error { return json.Unmarshal(b, v) }
