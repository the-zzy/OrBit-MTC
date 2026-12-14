from pathlib import Path
d=Path(__file__).parent
name='WebAPI_THKanbanFlash'
src=Path('library/jiban/_procedures')/(name+'.sql')
old=(d/(name+'.before.sql')).read_text(encoding='utf8')
ref=Path('library/zongzhuang/_procedures/WebAPI_THKanbanFlash.sql').read_text(encoding='utf8')
start="        + N'\" );".replace(' ','').strip()
a="        + N'\");"
b="    IF @Chunked = 0"
def part(s):return s[s.index(a):s.index(b,s.index(a))]
assert old.split('DECLARE @b64')[1].split('DECLARE @js')[0]==ref.split('DECLARE @b64')[1].split('DECLARE @js')[0]
assert old.count(part(old))==1 and not src.exists()
new=old.replace(part(old),part(ref))
assert new.count('    RETURN 0;')==1
new=new.replace('    SET NOCOUNT ON;','    BEGIN TRY\n    SET NOCOUNT ON;',1).replace('    RETURN 0;','''    RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrMsg NVARCHAR(2048) = N'ServerMessage:' + ERROR_MESSAGE();
        RAISERROR(N'%s', 16, 1, @ErrMsg);
        RETURN -1;
    END CATCH''')
src.write_text(new,encoding='utf8')
for file,s in [('deploy',new),('rollback',old)]:
 assert s.count('CREATE PROCEDURE dbo.'+name)==1
 (d/(file+'.sql')).write_text(s.replace('CREATE PROCEDURE dbo.'+name,'ALTER PROCEDURE dbo.'+name),encoding='utf8')
