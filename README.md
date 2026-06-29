# MPGS transformation to cron

This repository tracks the conversion of MPGS Informix 4GL programs from interactive workflows into cron-ready batch jobs and related read-only viewer/reporting utilities.

The current baseline includes the 8MF cash book update transformation:

- `8MF_batch.4gl` - automated batch version for scheduled execution
- `8mf_view.4gl` - read-only report viewer
- `8M_view.per` - shared viewer date selection form
- `8mf.sh` - wrapper script for batch/view execution

Additional MPGS programs can be added here as the transformation work continues.
