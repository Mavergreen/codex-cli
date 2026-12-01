#!/bin/sh
# Diagnostic command bound; kill descendants on expiry and preserve command exit/signal status.
set -eu
perl -e '
  my $seconds = shift @ARGV;
  die "invalid bound" unless $seconds =~ /^\d+$/ && $seconds > 0;
  my $pid = fork; die "fork: $!" unless defined $pid;
  if (!$pid) { setpgrp(0, 0); exec @ARGV or exit 127 }
  $SIG{ALRM} = sub { kill "KILL", -$pid; waitpid($pid, 0); print STDERR "diagnostic command exceeded $seconds seconds\n"; exit 124 };
  alarm $seconds; waitpid($pid, 0); exit($? & 127 ? 128 + ($? & 127) : $? >> 8);
' "$@"
