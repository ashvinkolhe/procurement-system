namespace procurement.db;
using { cuid, managed } from '@sap/cds/common';
// cuid = auto-generated UUID primary key
// managed = adds: createdAt, createdBy, modifiedAt, modifiedBy


// ENUMS — compile to CHECK constraints in HANA

type RequestStatus : String enum {
  Draft     = 'DRAFT';
  Pending   = 'PENDING';
  Approved  = 'APPROVED';
  Rejected  = 'REJECTED';
  Completed = 'COMPLETED';
  Closed    = 'CLOSED';
}
type Priority : String enum {
  Low    = 'LOW';
  Medium = 'MEDIUM';
  High   = 'HIGH';
  Urgent = 'URGENT';
}


// USERS

entity Users : cuid, managed {
  username   : String(100) not null;
  email      : String(200) not null;
  role       : String(50)  not null;  // Employee|Manager|SeniorManager|InventoryAdmin
  department : String(100);
  isActive   : Boolean default true;
}


// PURCHASE REQUESTS
// Core entity for the approval lifecycle

entity PurchaseRequests : cuid, managed {
  requestId   : String(20);              // auto-set in handler: REQ-00001
  itemName    : String(200) not null;
  description : String(1000);
  amount      : Decimal(15,2) not null;  // ALWAYS Decimal, NEVER Integer
  currency    : String(3) default 'USD';
  department  : String(100) not null;
  priority    : Priority default 'MEDIUM';
  status      : RequestStatus default 'DRAFT';
  notes       : String(2000);
  requestedBy : Association to Users;
  // Composition: ApprovalLogs BELONG to this request
  // Cascade delete: deleting PurchaseRequest also deletes its logs
  approvalLogs : Composition of many ApprovalLogs
                   on approvalLogs.request = $self;
}


// APPROVAL LOGS
// Every approve/reject action creates one entry

entity ApprovalLogs : cuid, managed {
  request    : Association to PurchaseRequests not null;
  approvedBy : Association to Users;
  action     : String(20) not null;  // Approved | Rejected | Escalated
  comment    : String(1000);
  level      : Integer default 1;    // 1 = Manager, 2 = SeniorManager
  amount     : Decimal(15,2);        // snapshot at time of approval
}


// AUDIT LOGS — every state change

entity AuditLogs : cuid {
  timestamp  : Timestamp @cds.on.insert: $now;
  userId     : String(200);
  action     : String(100);
  entityType : String(100);
  entityId   : String(100);
  oldValue   : String(4000);  // JSON: state before
  newValue   : String(4000);  // JSON: state after
}


// INVENTORY ITEMS
// Every physical item tracked in the system

entity InventoryItems : cuid, managed {
  itemId        : String(50);          // auto-set: ITEM-0001
  name          : String(200) not null;
  description   : String(500);
  quantity      : Integer default 0;
  unit          : String(20) default 'PCS';
  location      : String(200);
  status        : String(20) default 'Available'; // Available|Reserved|Depleted
  qrCode        : String(1000);  // stored QR value for scan matching
  category      : String(100);
  sourceRequest : Association to PurchaseRequests;
  usageLogs     : Composition of many UsageLogs on usageLogs.item = $self;
}


// USAGE LOGS — every stock movement
// quantityBefore + quantityAfter = full stock history

entity UsageLogs : cuid, managed {
  item           : Association to InventoryItems not null;
  direction      : String(10) not null;  // INBOUND | OUTBOUND | RETURN
  quantity       : Integer not null;
  issuedTo       : String(200);
  issuedBy       : String(200);
  returnedBy     : String(200);
  note           : String(1000);
  reference      : String(100);   // e.g., WO-001, REQ-00001
  quantityBefore : Integer;
  quantityAfter  : Integer;
}


// SCANNED ITEMS — QR scan sessions

entity ScannedItems : cuid, managed {
  rawData     : String(2000) not null;  // exact data from camera
  parsedData  : String(4000);           // JSON: parsed fields
  mode        : String(10) default 'INTAKE';  // INTAKE | ISSUE
  status      : String(20) default 'Pending'; // Pending|Matched|Saved|Error
  errorMsg    : String(500);
  matchedItem : Association to InventoryItems;
}