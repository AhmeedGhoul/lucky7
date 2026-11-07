in transaction panel when you create a transaction in the dropdown "where the money went " delete "collected by a member" and add by default member who receive it input , only when he choose bank delete it , its not required input 
both in expenses and revenue one is collected by member other is payed by member both not required
description higher


upload or take picture

reconcile n7i zok omha
advance n7i zok omha
settle advance n7i zok omha

fi withdrawl n7i petty cash w 5alih simple el reasons w el kol
fi deposit n7i petty cash

UI UX more friendly w awtha7 , w kan tnjm 7ot theme monopoly 

# 1. General Overview

FinBardo will integrate with the AIESEC GIS (Global Information System) API to automatically retrieve Exchange Participants (EPs) associated with AIESEC in Bardo.

The integration covers two main categories:

- **OGX (Outgoing Exchange):** Bardo members who are approved for an exchange opportunity abroad.
- **ICX (Incoming Exchange):** International participants who are hosted by AIESEC in Bardo and whose exchange has been realized.

The system will automatically fetch the participant's information and opportunity details, then create a record in the FinBardo financial tracking database.

The Finance team will subsequently select the payment method used by the EP.

# 2. Understanding OGX and ICX

Before configuring the integration, it is important to understand how AIESEC identifies the direction of an exchange.

| Category | How to identify Bardo | API filter | When to fetch |
|---|---|---|---|
| OGTA | Bardo is the Home LC | `person_committee: 1270` | Approved |
| OGTE | Bardo is the Home LC | `person_committee: 1270` | Approved |
| OGV | Bardo is the Home LC | `person_committee: 1270` | Approved |
| IGTA | Bardo is the Host LC | `opportunity_home_lc: 1270` | Realized |
| IGTE | Bardo is the Host LC | `opportunity_home_lc: 1270` | Realized |
| IGV | Bardo is the Host LC | `opportunity_home_lc: 1270` | Realized |

**The main distinction:**

- OGX: The participant belongs to Bardo (Home LC = BARDO) and travels abroad.
- ICX: The participant belongs to another entity, but Bardo is the hosting entity (Host LC = BARDO).

This distinction is essential because the two integrations use different filters and different fetching dates.

# 3. AIESEC GIS API Configuration

Both integrations use the same GraphQL endpoint.

### 3.1 Request configuration

| Parameter | Configuration |
|---|---|
| API Address | `https://gis-api.aiesec.org/graphql` |
| Request Method | POST |
| Request Type | GraphQL |
| Body Format | JSON |
| Authentication | API Token |
| Content-Type | `application/json` |
| Response Format | JSON |

### 3.2 Authorization

The API requires an authorization token to access AIESEC GIS data.

In Postman or Google Apps Script, configure the following header:

`Authorization: 0l-1nsM8vPptlNTIzkcascU46vg0gowP0-ytL59-q1Q`

The token must be stored securely. It should not be shared publicly or hardcoded in documentation.

### 3.3 Required HTTP Headers

| Header | Value |
|---|---|
| Authorization | Your GIS API Token |
| Content-Type | application/json |
| Accept | application/json |

# 4. OGX Integration – Approved Participants

### 4.1 Objective

The OGX integration retrieves all participants belonging to AIESEC Bardo who have received an approved application for an outgoing exchange opportunity.

It covers:
- OGTA – Global Talent
- OGTE – Global Teacher
- OGV – Global Volunteer

### 4.2 GraphQL request

**Endpoint:**

`POST https://gis-api.aiesec.org/graphql`

**Request body:**

```json
{
  "query": "query AllOpportunityApplication { allOpportunityApplication(filters: { person_committee: 1270 programmes: [7,8,9] date_approved: { from: \"START_DATE\" to: \"END_DATE\" } sort: date_approved } pagination: { page: 1, per_page: 3000 }) { data { id person { full_name id home_lc { name } home_mc { name } } created_at host_lc_name current_status date_approved opportunity { title id opportunity_duration_type { duration_type } programme { short_name_display } } } paging { total_pages } } }"
}
```

**Important filters:**

- `person_committee: 1270` identifies Bardo as the participant's Home LC.
- `programmes: [7,8,9]` retrieves the relevant exchange programmes.
- `date_approved` retrieves applications according to their approval date.
- `sort: date_approved` orders the results by approval date.

### 4.3 Information retrieved

For every approved application, the system retrieves:

| Field | Description |
|---|---|
| Applicant Name | Full name of the EP |
| Applicant ID | AIESEC person ID |
| Application ID | Unique application identifier |
| Status | Current application status |
| Home LC | Participant's home Local Committee |
| Home MC | Participant's home Member Committee |
| Host LC | Hosting entity |
| Date Approved | Date the application was approved |
| Created At | Application creation date |
| Opportunity Title | Name of the exchange opportunity |
| Opportunity ID | Unique opportunity identifier |
| Programme | GTa, GTe or GV |
| Duration Type | Short, Mid or Long |
| Slot Start Date | Planned opportunity start |
| Slot End Date | Planned opportunity end |

### 4.4 Expected result

Whenever a Bardo participant gets approved for an OGX opportunity, their information is automatically added to the FinBardo database.

The system should not create duplicate records for the same Application ID.

# 5. ICX Integration – Realized Participants

### 5.1 Objective

The ICX integration retrieves participants who have completed the realization milestone for an incoming exchange opportunity hosted by AIESEC Bardo.

It covers:

- IGTA – Incoming Global Talent
- IGTE – Incoming Global Teacher
- IGV – Incoming Global Volunteer

Unlike OGX, ICX does not use the participant's Home LC to identify Bardo.

Bardo must be identified as the hosting entity.

### 5.2 GraphQL request

**Endpoint:**

`POST https://gis-api.aiesec.org/graphql`

**Request body:**

```json
{
  "query": "query AllOpportunityApplication { allOpportunityApplication(filters: { opportunity_home_lc: 1270 programmes: [7,8,9] date_realized: { from: \"START_DATE\" to: \"END_DATE\" } sort: date_realized } pagination: { page: 1, per_page: 3000 }) { data { id person { full_name id home_lc { name } home_mc { name } } created_at host_lc_name current_status date_approved date_realized experience_end_date opportunity { title id opportunity_duration_type { duration_type } programme { short_name_display } } slot { start_date } } paging { total_pages } } }"
}
```

**Important filters:**

- `opportunity_home_lc: 1270` identifies opportunities hosted by Bardo.
- `programmes: [7,8,9]` retrieves the relevant exchange programmes.
- `date_realized` retrieves applications based on their realization date.
- `sort: date_realized` orders the results according to realization.

### 5.3 Information retrieved

For every realized application, the system retrieves:

| Field | Description |
|---|---|
| Applicant Name | Full name of the international EP |
| Applicant ID | AIESEC person ID |
| Application ID | Unique application identifier |
| Status | Current application status |
| Home LC | Participant's original Local Committee |
| Home MC | Participant's original Member Committee |
| Host LC | Hosting entity |
| Date Realized | Date the application became realized |
| Date Approved | Initial approval date |
| Created At | Application creation date |
| Slot Start Date | Planned opportunity start |
| Experience End Date | Experience end date |
| Opportunity Title | Name of the opportunity |
| Opportunity ID | Unique opportunity identifier |
| Programme | GTa, GTe or GV |
| Duration Type | Short, Mid or Long |

### 5.4 Expected result

Whenever an international participant gets realized for an opportunity hosted by AIESEC Bardo, their information is automatically added to the FinBardo database.

The system must avoid duplicate records using the Application ID.

# 6. Opportunity Classification and Duration

The API already provides the opportunity duration through:

`opportunity.opportunity_duration_type.duration_type`

The system must use this value rather than calculate the duration manually.

The expected values are:

| API Value | FinBardo Display |
|---|---|
| `short` | Short-term |
| `mid` | Mid-term |
| `long` | Long-term |

The programme is retrieved through:

`opportunity.programme.short_name_display`

The system should combine the exchange direction and programme to identify the correct category.

| Direction | Programme | FinBardo Category |
|---|---|---|
| Outgoing | GTa | OGTA |
| Outgoing | GTe | OGTE |
| Outgoing | GV | OGV |
| Incoming | GTa | IGTA |
| Incoming | GTe | IGTE |
| Incoming | GV | IGV |

This ensures that the Finance team can distinguish between all six exchange categories.

# 7. Automated Fetching and Synchronization

Both integrations should operate independently.

### OGX synchronization

1. Connect to the GIS API.
2. Retrieve applications using the Bardo Home LC filter.
3. Filter applications using their approval dates.
4. Retrieve all available pages.
5. Check whether the Application ID already exists.
6. Insert only new approved applications.
7. Update the last-fetch timestamp.

### ICX synchronization

1. Connect to the GIS API.
2. Retrieve applications using the Bardo hosting opportunity filter.
3. Filter applications using their realization dates.
4. Retrieve all available pages.
5. Check whether the Application ID already exists.
6. Insert only new realized applications.
7. Update the last-fetch timestamp.

### Fetching configuration

The existing implementation uses:

- Initial fetch: From the first day of the current month.
- Incremental fetch: From the last recorded synchronization date.
- Pagination: 3,000 records per page.
- Duplicate prevention: Application ID.
- Storage: Google Sheets, before integration into the FinBardo database.

The full-fetch function should be executed once to initialize the synchronization. The incremental functions should subsequently run automatically through Google Apps Script time-based triggers.

**Important implementation note:** The watermark should advance based on the maximum date observed in the API results, not only newly inserted records. An overlapping date window should also be used to prevent missing applications sharing the same timestamp.

# 8. Financial Collection Tracking in FinBardo

Once the API retrieves an EP, their information becomes available in the FinBardo financial tracking module.

However, retrieving an approved or realized application does not mean that the participant has already paid.

The payment information must therefore be completed manually by the Finance team.

### 8.1 Payment Method

Add a field called **Payment Method** to every EP financial record.

This field must be a dropdown containing:

| Option | Description |
|---|---|
| Bank 1 | Payment received in the first LC bank account |
| Bank 2 | Payment received in the second LC bank account |
| Cash | Payment received in cash |

The Finance member responsible for the collection selects the corresponding payment method.

### 8.2 Cash Collection – Conditional Field

When the Finance member selects **Cash**, an additional optional input field should appear.

**Field name:** Collected By / Cash Holder

**Description:** Identifies the member who collected the cash or currently holds the money.

Example:

- Payment Method: Cash
- Collected By: Member Name

This field must be optional, not required.

If the payment method is Bank 1 or Bank 2, the additional cash-holder field should remain hidden.

### 8.3 Expected Interface Behavior

| Payment Method | Cash Holder Field |
|---|---|
| Bank 1 | Hidden |
| Bank 2 | Hidden |
| Cash | Visible (Optional) |

This allows the Finance team to identify who is responsible for holding collected cash and facilitates future cash reconciliation and auditing.

# 9. Expected FinBardo Database Structure

The information retrieved from the API should be stored alongside the financial collection information.

The following represents the expected logical structure:

| Field | Source |
|---|---|
| Participant Name | GIS API |
| Applicant ID | GIS API |
| Application ID | GIS API |
| Exchange Category | Derived from direction + programme |
| Opportunity Title | GIS API |
| Opportunity Duration | GIS API |
| Home LC | GIS API |
| Host LC | GIS API |
| Date Approved | GIS API |
| Date Realized | GIS API |
| Slot Start Date | GIS API |
| Experience End Date | GIS API |
| Payment Method | Finance team |
| Cash Holder | Finance team – optional |
 
**Important:** The API fields are automatically populated. The payment method and cash-holder information are maintained by the Finance team.

# 10. Final Expected Workflow

The complete process should work as follows:

1. A participant gets approved for an OGX opportunity or realized for an ICX opportunity.
2. The automated integration detects the new application.
3. The API retrieves the participant's information.
4. The system identifies whether the participant belongs to OGX or ICX.
5. The system identifies the programme: GTA, GTE or GV.
6. The system identifies the duration: Short, Mid or Long.
7. The participant is added to the FinBardo database without duplication.
8. The Finance team accesses the participant's financial record.
9. The Finance team selects Bank 1, Bank 2 or Cash as the payment method.
10. If Cash is selected, an optional field appears to identify the member who collected or holds the money.

**Final objective:** FinBardo should provide a centralized and automatically updated list of all relevant OGX and ICX participants, with their exchange categories, opportunity durations and payment collection information, allowing the Finance team to monitor incoming EP-related financial transactions and maintain accountability for cash collections.

add a tab named operation to do all this and link it with pnl and other transation , it littreally transactions but this ones are more automated and indepanded than the manual input of transactions