# ZLM_MIGO_GR_WM in RAP

Create in this order in ADT (package ZLM_RAP_GR):
1. 05_classes/zlm_gr_wm_messages.txt  -> message class ZLM_GR_WM
2. 01_ddic/zlm_grwm_tables.abap       -> 3 tables
3. 05_classes/zcx_lm_gr_wm, zcl_lm_gr_wm_context, _document, _checks, _putaway, _posting
4. 02_cds/*                           -> 3 root views, 3 projections, 3 DDLX
5. 03_bdef/zr_lm_grwm_hdr.bdef        -> create draft tables with quick fix
6. 05_classes/zbp_r_lm_grwm_hdr       -> main source = first two classes; the rest goes to "Local Types"
7. 03_bdef/zc_lm_grwm_hdr.bdef, 04_service/service.txt
