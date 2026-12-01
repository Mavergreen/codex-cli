use std::{sync::Arc, thread, time::Duration};
fn main() {
    let mut poll = mio::Poll::new().unwrap();
    let wake = Arc::new(mio::Waker::new(poll.registry(), mio::Token(7)).unwrap());
    let mut events = mio::Events::with_capacity(16);
    for round in 0..128 {
        let workers: Vec<_> = (0..4).map(|_| {
            let wake = wake.clone();
            thread::spawn(move || { for _ in 0..16 { wake.wake().unwrap(); } })
        }).collect();
        for worker in workers { worker.join().unwrap(); }
        poll.poll(&mut events, Some(Duration::from_millis(500))).unwrap();
        assert!(events.iter().any(|e| e.token() == mio::Token(7)), "lost repeated/coalesced wake in round {round}");
    }
    eprintln!("128 repeated rounds, 8192 concurrent/coalesced wake calls OK");
}
