# Host tests of the pure-C modules and the check of the report figures.
# They need only gcc, make and python3: no board or SDK.
MODULES := src/alert src/app src/bench src/demo src/fence src/geofence

.PHONY: test stress sanitize report-check clean help

test:            ## unit tests of every pure-C module
	@for m in $(MODULES); do echo "== $$m"; $(MAKE) --no-print-directory -C $$m test || exit 1; done

stress:          ## randomized test of the geofence engine (about 3.8 million cases)
	$(MAKE) --no-print-directory -C src/geofence stress

sanitize:        ## engine tests under AddressSanitizer and UBSan
	$(MAKE) --no-print-directory -C src/geofence sanitize

report-check:    ## recompute every figure of the Engineering Report from its evidence
	python3 -I report/evidence/check_numbers.py

clean:           ## remove every host build artifact
	@for m in $(MODULES); do $(MAKE) --no-print-directory -C $$m clean; done

help:
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | sed 's/:.*## /\t/'
