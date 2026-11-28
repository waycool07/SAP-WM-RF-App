"======================================================================
" 02 CDS ROOT (BASIC) VIEW ENTITIES  - one DDLS source each in ADT
"======================================================================

@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GR WM - Receipt'
define root view entity ZR_LM_GRWM_HDR
  as select from zlm_grwm_hdr
  composition [0..*] of ZR_LM_GRWM_ITM as _Item
{
  key gr_uuid               as GrUuid,
      doc_number            as DocNumber,
      doc_type              as DocType,
      delivery_note         as DeliveryNote,
      plant                 as Plant,
      warehouse             as Warehouse,
      user_sloc             as UserStorageLocation,
      status                as Status,
      mat_doc               as MaterialDocument,
      mat_doc_year          as MaterialDocumentYear,
      putaway_tr            as PutawayTrNumber,
      @Semantics.user.createdBy: true
      created_by            as CreatedBy,
      @Semantics.systemDateTime.createdAt: true
      created_at            as CreatedAt,
      @Semantics.user.lastChangedBy: true
      last_changed_by       as LastChangedBy,
      @Semantics.systemDateTime.lastChangedAt: true
      last_changed_at       as LastChangedAt,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Item
}

@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GR WM - Receipt item'
define view entity ZR_LM_GRWM_ITM
  as select from zlm_grwm_itm
  association to parent ZR_LM_GRWM_HDR as _Receipt on $projection.GrUuid = _Receipt.GrUuid
  composition [0..*] of ZR_LM_GRWM_SER as _Serial
{
  key item_uuid       as ItemUuid,
      gr_uuid         as GrUuid,
      doc_item        as DocItem,
      deliv_item      as DeliveryItem,
      material        as Material,
      material_text   as MaterialText,
      plant           as Plant,
      stor_loc        as StorageLocation,
      stor_loc_text   as StorageLocationText,
      fixed_bin       as FixedBin,
      batch           as Batch,
      val_type        as ValuationType,
      stock_type      as StockType,
      uom             as Uom,
      @Semantics.quantity.unitOfMeasure: 'Uom'
      order_qty       as OrderQty,
      @Semantics.quantity.unitOfMeasure: 'Uom'
      open_qty        as OpenQty,
      @Semantics.quantity.unitOfMeasure: 'Uom'
      max_qty         as MaxQty,
      @Semantics.quantity.unitOfMeasure: 'Uom'
      entry_qty       as EntryQty,
      unlimited       as Unlimited,
      over_del_tol    as OverDeliveryTolerance,
      serial_profile  as SerialProfile,
      requisitioner   as Requisitioner,
      acct_assignment as AccountAssignment,
      put_stor_type   as PutawayStorageType,
      put_bin         as PutawayBin,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Receipt,
      _Serial
}

@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'GR WM - Serial number'
define view entity ZR_LM_GRWM_SER
  as select from zlm_grwm_ser
  association        to parent ZR_LM_GRWM_ITM as _Item    on $projection.ItemUuid = _Item.ItemUuid
  association [1..1] to ZR_LM_GRWM_HDR        as _Receipt on $projection.GrUuid   = _Receipt.GrUuid
{
  key ser_uuid  as SerUuid,
      gr_uuid   as GrUuid,
      item_uuid as ItemUuid,
      serial_no as SerialNo,
      @Semantics.systemDateTime.localInstanceLastChangedAt: true
      local_last_changed_at as LocalLastChangedAt,
      _Item,
      _Receipt
}
