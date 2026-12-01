#include <sys/event.h>
#include <sys/time.h>
#include <unistd.h>
#include <pthread.h>
#include <stdio.h>
#include <string.h>
struct args { int kq; int old; };
void *wake(void *p) {
 struct args *a=p; struct kevent ev; usleep(50000);
 EV_SET(&ev,0,EVFILT_USER,EV_ADD|(a->old?EV_RECEIPT:EV_ONESHOT),NOTE_TRIGGER,0,0);
 int n=kevent(a->kq,&ev,1,a->old?&ev:0,a->old?1:0,0);
 fprintf(stderr,"%s wake call=%d flags=%x data=%ld\n",a->old?"legacy":"new",n,ev.flags,(long)ev.data);return 0;
}
int main(int argc,char **argv) {
 int old=argc>1;int kq=kqueue();struct kevent ev;
 if(old) {EV_SET(&ev,0,EVFILT_USER,EV_ADD|EV_CLEAR|EV_RECEIPT,0,0,0);if(kevent(kq,&ev,1,&ev,1,0)<0)return 2;}
 struct args a={kq,old};pthread_t t;pthread_create(&t,0,wake,&a);
 struct timespec timeout={0,500000000};int n=kevent(kq,0,0,&ev,1,&timeout);
 fprintf(stderr,"%s delivered=%d\n",old?"legacy":"new",n);
 pthread_join(t,0);close(kq);return n==1?0:1;
}
