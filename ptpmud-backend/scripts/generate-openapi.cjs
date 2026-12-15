// Run: node scripts/generate-openapi.cjs. No third-party packages required.
const fs = require('node:fs');
const path = require('node:path');
const schemas = {};
const string = maxLength => ({type:'string',...(maxLength?{maxLength}:{})});
const uuid = {type:'string',format:'uuid'};
const date = {type:'string',format:'date'};
const instant = {type:'string',format:'date-time'};
const integer = {type:'integer',format:'int64',minimum:0};
const bool = {type:'boolean'};
const ref = name => ({$ref:'#/components/schemas/'+name});
const enumeration = values => ({type:'string',enum:values.split(' ')});
const role=enumeration('OWNER ADMIN MEMBER VIEWER');
const status=enumeration('BACKLOG TODO IN_PROGRESS IN_REVIEW DONE CANCELED');
const priority=enumeration('LOW MEDIUM HIGH URGENT');
const issueType=enumeration('TASK BUG STORY');
function object(name,properties,required=[]) { schemas[name]={type:'object',properties,...(required.length?{required}:{})}; }
const email={type:'string',format:'email',maxLength:254};
const password={type:'string',format:'password',minLength:8,maxLength:72,description:'At most 72 UTF-8 bytes. Never trim passwords.'};
object('RegisterRequest',{email,displayName:string(100),password},['email','displayName','password']);
object('LoginRequest',{email,password},['email','password']);
object('Refresh',{refreshToken:{...string(128),minLength:43}},['refreshToken']);
object('Profile',{displayName:string(100)},['displayName']);
object('Password',{currentPassword:password,newPassword:password},['currentPassword','newPassword']);
object('UserResponse',{id:uuid,email,displayName:string(100),createdAt:instant});
object('LoginResponse',{accessToken:string(),tokenType:{type:'string',const:'Bearer'},expiresIn:integer,user:ref('UserResponse'),refreshToken:string(),refreshExpiresIn:integer});
object('WorkspaceRequest',{name:string(150),description:string(5000)},['name']);
object('WorkspaceUpdate',{name:string(150),description:string(5000),version:integer},['name','version']);
object('WorkspaceView',{id:uuid,ownerId:uuid,name:string(),description:string(),role,version:integer,createdAt:instant});
object('MemberRequest',{email,role},['email','role']);
object('RoleRequest',{role},['role']);
object('OwnerRequest',{userId:uuid},['userId']);
object('MemberView',{userId:uuid,email,displayName:string(),role,joinedAt:instant});
object('ProjectRequest',{key:{...string(10),pattern:'^[A-Z][A-Z0-9]{1,9}$'},name:string(150),description:string(10000)},['key','name']);
object('ProjectUpdate',{name:string(150),description:string(10000),archived:bool,version:integer},['name','version']);
object('ProjectView',{id:uuid,workspaceId:uuid,key:string(),name:string(),description:string(),archived:bool,version:integer,createdAt:instant});
const sprintFields={name:string(150),goal:string(5000),startDate:date,endDate:date};
object('SprintRequest',sprintFields,['name','startDate','endDate']);
object('SprintUpdate',{...sprintFields,version:integer},['name','startDate','endDate','version']);
object('VersionRequest',{version:integer},['version']);
object('SprintView',{id:uuid,projectId:uuid,...sprintFields,status:enumeration('PLANNED ACTIVE COMPLETED'),startedAt:instant,completedAt:instant,version:integer});
const issueFields={title:string(200),description:string(20000),type:issueType,priority,assigneeId:uuid,sprintId:uuid,dueDate:date};
object('IssueRequest',{...issueFields,parentId:uuid},['title','type','priority']);
object('IssueUpdate',{...issueFields,version:integer},['title','type','priority','version']);
object('MoveRequest',{status,beforeIssueId:uuid,version:integer},['status','version']);
object('IssueView',{id:uuid,projectId:uuid,key:string(),createdBy:uuid,...issueFields,parentId:uuid,status,position:integer,version:integer,createdAt:instant,updatedAt:instant});
object('CommentRequest',{body:string(10000)},['body']);
object('CommentUpdate',{body:string(10000),version:integer},['body','version']);
object('CommentView',{id:uuid,issueId:uuid,authorId:uuid,body:string(),version:integer,createdAt:instant,updatedAt:instant});
object('NotificationView',{id:uuid,workspaceId:uuid,issueId:uuid,type:string(),message:string(),read:bool,createdAt:instant});
object('Statistics',{total:integer,completed:integer,canceled:integer,overdue:integer,completionPercent:{type:'number'},byStatus:{type:'object',additionalProperties:integer},byPriority:{type:'object',additionalProperties:integer},byAssignee:{type:'object',additionalProperties:integer}});
object('SystemInfo',{application:string(),message:string()});
object('ProblemDetail',{type:string(),title:string(),status:integer,detail:string(),instance:string(),errors:{type:'object',additionalProperties:string()}});
object('Count',{count:integer}); object('Updated',{updated:integer});
for(const name of ['WorkspaceView','ProjectView','IssueView','CommentView','NotificationView']) object(name+'Page',{content:{type:'array',items:ref(name)},page:integer,size:integer,totalElements:integer,totalPages:integer});
schemas.Board={type:'object',properties:Object.fromEntries(status.enum.map(s=>[s,{type:'array',items:ref('IssueView')}]))};
const routes=[];
function add(method,url,summary,request,response,options={}) {routes.push({method,url,summary,request,response,...options});}
add('get','/system/info','Application information',null,'SystemInfo',{public:true});
add('post','/auth/register','Register account','RegisterRequest','UserResponse',{public:true,code:201});
add('post','/auth/login','Login and create a session','LoginRequest','LoginResponse',{public:true});
add('post','/auth/refresh','Rotate refresh token','Refresh','LoginResponse',{public:true});
add('post','/auth/logout','Revoke current session',null,null,{code:204});
add('get','/auth/me','Current account',null,'UserResponse');
add('put','/auth/me','Update display name','Profile','UserResponse');
add('post','/auth/change-password','Change password and revoke all sessions','Password',null,{code:204});
add('get','/workspaces','List joined workspaces',null,'WorkspaceViewPage',{paged:true});
add('post','/workspaces','Create workspace','WorkspaceRequest','WorkspaceView',{code:201});
add('get','/workspaces/{id}','Get workspace',null,'WorkspaceView');
add('put','/workspaces/{id}','Update workspace','WorkspaceUpdate','WorkspaceView');
add('delete','/workspaces/{id}','Delete workspace and its project data',null,null,{code:204});
add('get','/workspaces/{id}/members','List members',null,'MemberView',{array:true});
add('post','/workspaces/{id}/members','Add an existing registered account','MemberRequest','MemberView',{code:201});
add('put','/workspaces/{id}/members/{userId}','Change membership role','RoleRequest','MemberView');
add('delete','/workspaces/{id}/members/{userId}','Remove member or leave workspace',null,null,{code:204});
add('put','/workspaces/{id}/owner','Transfer ownership','OwnerRequest','WorkspaceView');
add('get','/workspaces/{workspaceId}/projects','List projects',null,'ProjectViewPage',{paged:true});
add('post','/workspaces/{workspaceId}/projects','Create project','ProjectRequest','ProjectView',{code:201});
add('get','/projects/{id}','Get project',null,'ProjectView');
add('put','/projects/{id}','Update or archive project','ProjectUpdate','ProjectView');
add('delete','/projects/{id}','Delete project and its data',null,null,{code:204});
add('get','/projects/{projectId}/sprints','List sprints',null,'SprintView',{array:true});
add('post','/projects/{projectId}/sprints','Create planned sprint','SprintRequest','SprintView',{code:201});
add('get','/sprints/{id}','Get sprint',null,'SprintView');
add('put','/sprints/{id}','Update planned or active sprint','SprintUpdate','SprintView');
add('delete','/sprints/{id}','Delete planned sprint; detach its issues',null,null,{code:204});
add('post','/sprints/{id}/start','Start planned sprint','VersionRequest','SprintView');
add('post','/sprints/{id}/complete','Complete active sprint','VersionRequest','SprintView');
add('get','/projects/{projectId}/issues','Search and filter issues',null,'IssueViewPage',{paged:true,queries:{status,priority,assigneeId:uuid,sprintId:uuid,search:string(200)}});
add('post','/projects/{projectId}/issues','Create issue or subtask','IssueRequest','IssueView',{code:201});
add('get','/projects/{projectId}/board','Kanban columns',null,'Board',{queries:{sprintId:uuid}});
add('get','/projects/{projectId}/statistics','Project or sprint statistics',null,'Statistics',{queries:{sprintId:uuid}});
add('get','/issues/{id}','Get issue',null,'IssueView');
add('put','/issues/{id}','Update issue fields','IssueUpdate','IssueView');
add('delete','/issues/{id}','Delete issue and its subtasks',null,null,{code:204,queries:{version:integer},requiredQueries:['version']});
add('post','/issues/{id}/move','Move issue before anchor in a Kanban column','MoveRequest','IssueView');
add('get','/issues/{id}/subtasks','List direct subtasks',null,'IssueView',{array:true});
add('get','/issues/{issueId}/comments','List comments',null,'CommentViewPage',{paged:true});
add('post','/issues/{issueId}/comments','Add comment','CommentRequest','CommentView',{code:201});
add('put','/comments/{id}','Edit comment','CommentUpdate','CommentView');
add('delete','/comments/{id}','Delete comment',null,null,{code:204,queries:{version:integer},requiredQueries:['version']});
add('get','/notifications','List own notifications',null,'NotificationViewPage',{paged:true,queries:{unreadOnly:bool}});
add('get','/notifications/unread-count','Count own unread notifications',null,'Count');
add('patch','/notifications/{id}/read','Mark own notification read',null,'NotificationView');
add('patch','/notifications/read-all','Mark all own notifications read',null,'Updated');
const paths={};
for(const r of routes) {
 const parameters=[...r.url.matchAll(/\{(\w+)\}/g)].map(m=>({name:m[1],in:'path',required:true,schema:uuid}));
 if(r.paged) parameters.push({name:'page',in:'query',schema:{type:'integer',minimum:0,default:0}},{name:'size',in:'query',schema:{type:'integer',minimum:1,maximum:100,default:20}});
 for(const [name,schema] of Object.entries(r.queries||{})) parameters.push({name,in:'query',required:(r.requiredQueries||[]).includes(name),schema});
 const response=r.array?{type:'array',items:ref(r.response)}:ref(r.response);
 const responses={[r.code||200]:{description:r.code===204?'No content':'Success',...(r.response?{content:{'application/json':{schema:response}}}:{})}};
 for(const code of [400,401,403,404,409]) responses[code]={description:({400:'Invalid input',401:'Authentication required or session invalid',403:'Permission denied',404:'Resource not found',409:'Conflict or stale version'})[code],content:{'application/problem+json':{schema:ref('ProblemDetail')}}};
 const operation={summary:r.summary,operationId:r.method+'_'+r.url.replace(/[^a-zA-Z0-9]/g,'_'),tags:[r.url.split('/')[1]],...(parameters.length?{parameters}:{}),...(r.public?{security:[]}:{}),responses};
 if(r.request) operation.requestBody={required:true,content:{'application/json':{schema:ref(r.request)}}};
 (paths[r.url]??={})[r.method]=operation;
}
const spec={openapi:'3.1.0',info:{title:'DevFlow API',version:'1.0.0',description:'Desktop project management backend. All paths are relative to /api/v1. WebSocket protocol is documented in API.md.'},servers:[{url:'http://localhost:8080/api/v1'}],security:[{bearerAuth:[]}],paths,components:{securitySchemes:{bearerAuth:{type:'http',scheme:'bearer',bearerFormat:'JWT'}},schemas}};
// Explicit null clears optional fields on PUT. Response DTOs also serialize these as null.
const nullableFields={
 WorkspaceRequest:['description'],WorkspaceUpdate:['description'],WorkspaceView:['description'],
 ProjectRequest:['description'],ProjectUpdate:['description'],ProjectView:['description'],
 SprintRequest:['goal'],SprintUpdate:['goal'],SprintView:['goal','startedAt','completedAt'],
 IssueRequest:['description','assigneeId','sprintId','parentId','dueDate'],
 IssueUpdate:['description','assigneeId','sprintId','dueDate'],
 IssueView:['description','assigneeId','sprintId','parentId','dueDate'],
 MoveRequest:['beforeIssueId'],NotificationView:['issueId']
};
for(const [name,fields] of Object.entries(nullableFields)) for(const field of fields) {
 schemas[name].properties[field]={anyOf:[schemas[name].properties[field],{type:'null'}]};
}
schemas.Password.properties.currentPassword={type:'string',format:'password',minLength:1,maxLength:72};
for(const name of ['UserResponse','LoginResponse','WorkspaceView','MemberView','ProjectView','SprintView','IssueView','CommentView','NotificationView','Statistics','SystemInfo','Count','Updated',
 'WorkspaceViewPage','ProjectViewPage','IssueViewPage','CommentViewPage','NotificationViewPage','Board']) {
 schemas[name].required=Object.keys(schemas[name].properties);
}
const docs=path.resolve(__dirname,'../docs');fs.mkdirSync(docs,{recursive:true});fs.writeFileSync(path.join(docs,'openapi.json'),JSON.stringify(spec,null,2)+'\n');
console.log(`Generated ${routes.length} API operations and ${Object.keys(schemas).length} schemas.`);
