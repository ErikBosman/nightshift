%title Race condition
%about a test that fails once in five hundred times
%group code
%let addr = 0x7b@{hex 10}
%log test_transfer fails sometimes. "just run it again"
%cd ~/src/@{project}
$ cd src/@{project} && git pull -q && gh run list --workflow test --limit 60 --json conclusion -q '.[].conclusion' | sort | uniq -c
%wait 2 4
      @{int 4 7} failure
     @{int 53 56} success
$ gh run view --log-failed $(gh run list --status failure --limit 1 --json databaseId -q '.[].databaseId') | tail -5 | cut -f3 | cut -c30-
%wait 2 4
[ RUN      ] Bank.TransferKeepsTotal
tests/bank_test.cc:44: Failure
Expected equality of these values:
  total    Which is: @{int 9990 9999}
  10000
%thought money disappears. "just run it again" is not an answer when money disappears
$ sed -n '24,46p' tests/bank_test.cc
TEST(Bank, TransferKeepsTotal)
{
    Bank bank(10, 1000);            // ten accounts, 1000 each

    std::vector<std::jthread> clerks;
    for (int c = 0; c < 8; c++)
        clerks.emplace_back([&, c] {
            std::minstd_rand rnd(c);
            for (int i = 0; i < 20000; i++)
                bank.transfer(rnd() % 10, rnd() % 10, 1 + rnd() % 5);
        });
    clerks.clear();                 // waits for all of them

    int total = 0;
    for (int a = 0; a < 10; a++)
        total += bank.balance(a);
    EXPECT_EQ(total, 10000);
}
$ ./build/tests --gtest_filter=Bank.TransferKeepsTotal --gtest_repeat=500 --gtest_brief=1 | grep -c FAILED
%wait 16 28
@{int 1 3}
%thought one in a few hundred. so it is real, and it happens here too
$ sed -n '58,92p' src/bank.cc
bool Bank::transfer(int from, int to, int amount)
{
    if (from == to)
        return true;

    Account &a = accounts_[from];
    Account &b = accounts_[to];

    // smallest number first, so that two clerks never wait for each other
    std::scoped_lock first(from < to ? a.lock : b.lock);
    std::scoped_lock second(from < to ? b.lock : a.lock);

    if (a.balance < amount)
        return false;

    a.balance -= amount;
    b.balance += amount;
    log_.push(from, to, amount);

    if (++since_check_ >= 1000)
        rebalance();
    return true;
}
%thought locks look right. order is right. since_check_ is shared by everybody, without a lock. and rebalance?
$ cmake -B build-tsan -DSANITIZE=thread >/dev/null && cmake --build build-tsan -j8 | tail -1
%wait 24 40
[100%] Built target tests
$ ./build-tsan/tests --gtest_filter=Bank.TransferKeepsTotal 2>&1 | head -32
%wait 5 10
[ RUN      ] Bank.TransferKeepsTotal
==================
@{red WARNING: ThreadSanitizer: data race} (pid=@{int 20000 90000})
  @{blue Write of size 4 at @{addr} by thread T3 (mutexes: write M0, write M1):}
    #0 Bank::transfer(int, int, int) src/bank.cc:76
    #1 operator() tests/bank_test.cc:34

  @{blue Previous write of size 4 at @{addr} by thread T1 (mutexes: write M2, write M3):}
    #0 Bank::transfer(int, int, int) src/bank.cc:76
    #1 operator() tests/bank_test.cc:34

SUMMARY: ThreadSanitizer: data race src/bank.cc:76 in Bank::transfer(int, int, int)
==================
==================
@{red WARNING: ThreadSanitizer: data race} (pid=@{int 20000 90000})
  @{blue Read of size 4 at 0x7b@{hex 10} by thread T5 (mutexes: write M4, write M5):}
    #0 Bank::rebalance() src/bank.cc:101
    #1 Bank::transfer(int, int, int) src/bank.cc:77

  @{blue Previous write of size 4 at 0x7b@{hex 10} by thread T2 (mutexes: write M1, write M6):}
    #0 Bank::transfer(int, int, int) src/bank.cc:73

SUMMARY: ThreadSanitizer: data race src/bank.cc:101 in Bank::rebalance()
==================
%thought two of them. the counter is harmless by accident, the second one eats the money
$ sed -n '95,112p' src/bank.cc
// Move money from the fullest account to the emptiest one.
void Bank::rebalance()
{
    since_check_ = 0;
    int lo = 0, hi = 0;
    for (int i = 1; i < size(); i++) {
        if (accounts_[i].balance < accounts_[lo].balance) lo = i;
        if (accounts_[i].balance > accounts_[hi].balance) hi = i;
    }
    int half = (accounts_[hi].balance - accounts_[lo].balance) / 2;
    accounts_[hi].balance -= half;
    accounts_[lo].balance += half;
}
%thought no locks at all. it runs with the two locks of whoever happened to be the thousandth
%thought another clerk writes to hi at the same moment, and one of the two writes is lost
%thought rebalance cannot take locks here, the caller has two. so: call it after they are released
%think 8 16
%vim fix.patch
--- a/src/bank.cc
+++ b/src/bank.cc
@@ -64,30 +64,38 @@
-    // smallest number first, so that two clerks never wait for each other
-    std::scoped_lock first(from < to ? a.lock : b.lock);
-    std::scoped_lock second(from < to ? b.lock : a.lock);
+    {
+        // takes both without the risk of waiting for each other
+        std::scoped_lock both(a.lock, b.lock);

-    if (a.balance < amount)
-        return false;
+        if (a.balance < amount)
+            return false;

-    a.balance -= amount;
-    b.balance += amount;
-    log_.push(from, to, amount);
+        a.balance -= amount;
+        b.balance += amount;
+        log_.push(from, to, amount);
+    }

-    if (++since_check_ >= 1000)
+    // exactly one clerk is the thousandth, and holds no locks any more
+    if (since_check_.fetch_add(1) % 1000 == 999)
         rebalance();
     return true;
 }

 void Bank::rebalance()
 {
-    since_check_ = 0;
+    std::vector<std::unique_lock<std::mutex>> all;
+    for (Account &x : accounts_)            // always in the same order
+        all.emplace_back(x.lock);
%end
$ patch -p1 < fix.patch && sed -i 's/int since_check_ = 0;/std::atomic<unsigned> since_check_{0};/' src/bank.h && rm fix.patch
patching file src/bank.cc
%thought wait. scoped_lock avoids waiting by letting go and trying again, rebalance takes them in order. together fine
$ cmake --build build-tsan -j8 | tail -1 && ./build-tsan/tests --gtest_brief=1 2>&1 | tail -3
%wait 26 44
[100%] Built target tests
[==========] @{int 80 190} tests from @{int 11 30} test suites ran. (@{int 20000 39000} ms total)
[  @{green PASSED}  ] @{int 80 190} tests.
$ cmake --build build -j8 | tail -1 && time ./build/tests --gtest_filter=Bank.TransferKeepsTotal --gtest_repeat=5000 --gtest_brief=1 | grep -c FAILED
%wait 60 90
[100%] Built target tests
0

real	1m@{int 1 20}.@{int 100 900}s
user	8m@{int 10 50}.@{int 100 900}s
sys	1m@{int 10 50}.@{int 100 900}s
%thought five thousand times, zero. expected about fifteen before
$ git commit -qam 'bank: take all locks before moving money around' && git push -q && gh workflow run test-tsan.yml
%wait 2 4
@{green ✓} Created workflow_dispatch event for test-tsan.yml at main
%notes
the flaky test was right all along: rebalance() moved money without locks
fixed, 5000 runs without failure. thread sanitizer runs every night from now on
check in production: is the total of all accounts still correct? probably a few cents off
%end
%shownotes
