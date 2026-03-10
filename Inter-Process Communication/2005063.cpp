#include <iostream>
#include <thread>
#include <vector>
#include <semaphore.h>
#include <mutex>
#include <chrono>
#include <random>
#include <algorithm>

using namespace std;
using namespace chrono;

struct Visitor {
    int id;
    bool isPremium;
};

int N, M;
int w, x, y, z;

sem_t gallery1;
sem_t corridor;
sem_t db;
sem_t rc_lock;
sem_t wc_lock;
sem_t access_lock;

sem_t step1;
sem_t step2;
sem_t step3;

int rc = 0;
int wc = 0;

mutex printingMutex;

steady_clock::time_point startTime;

int getCurrentTimestamp() {
    return duration_cast<seconds>(steady_clock::now() - startTime).count();
}

void slp(int timeUnits) {
    this_thread::sleep_for(chrono::seconds(timeUnits));
}

void start(Visitor visitor) {
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " has arrived at A at timestamp " << getCurrentTimestamp() << endl;
    }

    slp(w);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " has arrived at B at timestamp " << getCurrentTimestamp() << endl;
    }

    sem_wait(&step1);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " is at step 1 at timestamp " << getCurrentTimestamp() << endl;
    }
    slp(1);

    sem_wait(&step2);
    sem_post(&step1);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " is at step 2 at timestamp " << getCurrentTimestamp() << endl;
    }
    slp(1);

    sem_wait(&step3);
    sem_post(&step2);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " is at step 3 at timestamp " << getCurrentTimestamp() << endl;
    }
    slp(1);

    sem_wait(&gallery1);
    sem_post(&step3);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " is at C (entered Gallery 1) at timestamp " << getCurrentTimestamp() << endl;
    }
    slp(x);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " is at D (exiting Gallery 1) at timestamp " << getCurrentTimestamp() << endl;
    }

    sem_wait(&corridor);
    sem_post(&gallery1);
    slp(1);
    sem_post(&corridor);
    {
        lock_guard<mutex> lock(printingMutex);
        cout << "Visitor " << visitor.id << " is at E (entered Gallery 2) at timestamp " << getCurrentTimestamp() << endl;
    }

    slp(y);

    if (visitor.isPremium) {
        sem_wait(&wc_lock);
        wc++;
        if (wc == 1) {
            sem_wait(&access_lock);
        }
        sem_post(&wc_lock);

        sem_wait(&db);
        {
            lock_guard<mutex> lock(printingMutex);
            cout << "Premium Visitor " << visitor.id << " is inside the photo booth at timestamp " << getCurrentTimestamp() << endl;
        }
        slp(z);
        sem_post(&db);

        sem_wait(&wc_lock);
        wc--;
        if (wc == 0) {
            sem_post(&access_lock);
        }
        sem_post(&wc_lock);
        {
            lock_guard<mutex> lock(printingMutex);
            cout << "Premium Visitor " << visitor.id << " has exited the photo booth at timestamp " << getCurrentTimestamp() << endl;
        }
    } else {
        sem_wait(&access_lock);
        sem_wait(&rc_lock);
        rc++;
        if (rc == 1) {
            sem_wait(&db);
        }
        sem_post(&rc_lock);
        sem_post(&access_lock);
        {
            lock_guard<mutex> lock(printingMutex);
            cout << "Standard Visitor " << visitor.id << " is inside the photo booth at timestamp " << getCurrentTimestamp() << endl;
        }
        slp(z);
        sem_wait(&rc_lock);
        rc--;
        if (rc == 0) {
            sem_post(&db);
        }
        sem_post(&rc_lock);
        {
            lock_guard<mutex> lock(printingMutex);
            cout << "Standard Visitor " << visitor.id << " has exited the photo booth at timestamp " << getCurrentTimestamp() << endl;
        }
    }
}

int randomDelay(double lambda) {
    random_device rd;
    mt19937 generator(rd());
    poisson_distribution<int> distribution(lambda);
    return distribution(generator);
}

int main(int argc, char* argv[]) {
    if (argc != 7) {
        cout << "Usage: " << argv[0] << " <N> <M> <w> <x> <y> <z>" << endl;
        return 1;
    }

    N = stoi(argv[1]);
    M = stoi(argv[2]);
    w = stoi(argv[3]);
    x = stoi(argv[4]);
    y = stoi(argv[5]);
    z = stoi(argv[6]);

    startTime = steady_clock::now();

    sem_init(&gallery1, 0, 5);
    sem_init(&corridor, 0, 3);
    sem_init(&db, 0, 1);
    sem_init(&rc_lock, 0, 1);
    sem_init(&wc_lock, 0, 1);
    sem_init(&access_lock, 0, 1);
    sem_init(&step1, 0, 1);
    sem_init(&step2, 0, 1);
    sem_init(&step3, 0, 1);

    vector<Visitor> allVisitors;
    for (int i = 0; i < N; ++i) {
        allVisitors.push_back({1001 + i, false});
    }
    for (int i = 0; i < M; ++i) {
        allVisitors.push_back({2001 + i, true});
    }

    random_device rd;
    mt19937 generator(rd());
    shuffle(allVisitors.begin(), allVisitors.end(), generator);

    vector<thread> visitors;
    for (const auto& visitor : allVisitors) {
        int delay = randomDelay(1.0);
        slp(delay);
        visitors.push_back(thread(start, visitor));
    }

    for (auto& visitor : visitors) {
        visitor.join();
    }

    sem_destroy(&gallery1);
    sem_destroy(&corridor);
    sem_destroy(&db);
    sem_destroy(&rc_lock);
    sem_destroy(&wc_lock);
    sem_destroy(&access_lock);
    sem_destroy(&step1);
    sem_destroy(&step2);
    sem_destroy(&step3);

    return 0;
}
