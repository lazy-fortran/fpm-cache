program test_fpm_cache
    !! Acceptance tests from PLAN.md: real fpm, fortcache and gfortran on a
    !! generated project. FPM_CACHE_BIN names a directory holding fpm-cache
    !! and fortcache.
    use fortcache_os, only: PATH_LEN, os_run, os_mkdir_p, os_rmtree, os_pid, &
        os_is_file
    implicit none

    character(len=PATH_LEN) :: bin, root, project
    character(len=:), allocatable :: out, err, path_with
    integer :: failures, status, misses

    failures = 0
    call get_environment_variable('FPM_CACHE_BIN', bin)
    if (len_trim(bin) == 0) call path_dir('fpm-cache', bin)
    if (len_trim(bin) == 0 .or. .not. os_is_file(trim(bin)//'/fpm-cache') .or. &
        .not. os_is_file(trim(bin)//'/fortcache')) then
        print '(a)', 'SKIP test_fpm_cache: no directory with fpm-cache and '// &
            'fortcache (FPM_CACHE_BIN or PATH)'
        stop
    end if
    write (root, '(a,i0)') '/var/tmp/fpm-cache-test-', os_pid()
    if (.not. os_rmtree(trim(root))) stop 2
    project = trim(root)//'/demo'
    if (.not. os_mkdir_p(trim(project)//'/src')) stop 2
    if (.not. os_mkdir_p(trim(project)//'/app')) stop 2
    call write_file(trim(project)//'/fpm.toml', 'name = "demo"')
    call write_file(trim(project)//'/src/demo_m.f90', 'module demo_m'//nl()// &
        'contains'//nl()//'integer function answer()'//nl()//'answer = 42'//nl()// &
        'end function'//nl()//'end module')
    call write_file(trim(project)//'/app/main.f90', 'program main'//nl()// &
        'use demo_m'//nl()//'print "(i0)", answer()'//nl()//'end program')
    path_with = 'PATH='//trim(bin)//':'//trim(get_path())

    status = fpm_cache('run', out)
    call expect(status == 0 .and. index(out, '42') > 0, &
        'fpm cache run builds and runs the program')
    misses = stat('misses')
    call expect(misses == 2, 'the first build compiles both sources')
    status = sh('rm -rf build')
    status = fpm_cache('build', out)
    call expect(status == 0 .and. stat('misses') == misses .and. &
        stat('hits') == 2, 'a rebuild after removing build/ only hits')
    status = fpm_cache('run --profile release', out)
    call expect(status == 0 .and. index(out, '42') > 0 .and. &
        stat('misses') == misses + 2, 'fpm options pass through')
    call write_file(trim(project)//'/src/demo_m.f90', 'module demo_m'//nl()// &
        'contains'//nl()//'integer function answer()'//nl()//'answer = (')
    status = fpm_cache('build', out)
    call expect(status /= 0, 'a failing build fails')
    status = sh('env PATH=/usr/bin:/bin '''//trim(bin)//'/fpm-cache'' build')
    call expect(status == 127 .and. index(err, 'fortcache is not on PATH') > 0, &
        'a missing fortcache is reported')

    if (os_rmtree(trim(root))) continue
    if (failures > 0) then
        print '(i0,a)', failures, ' failure(s)'
        stop 1
    end if
    print '(a)', 'test_fpm_cache: all checks passed'

contains

    subroutine path_dir(name, dir)
        character(len=*), intent(in) :: name
        character(len=PATH_LEN), intent(out) :: dir
        character(len=32768) :: p
        integer :: start, colon, stop

        dir = ''
        p = get_path()
        start = 1
        do while (start <= len_trim(p))
            colon = index(p(start:), ':')
            stop = len_trim(p)
            if (colon > 0) stop = start + colon - 2
            dir = p(start:stop)
            start = stop + 2
            if (os_is_file(trim(dir)//'/'//name)) return
        end do
        dir = ''
    end subroutine path_dir

    function get_path() result(p)
        character(len=32768) :: p

        call get_environment_variable('PATH', p)
    end function get_path

    integer function fpm_cache(command, output) result(rc)
        character(len=*), intent(in) :: command
        character(len=:), allocatable, intent(out) :: output

        rc = sh('env '//path_with//' FORTCACHE_DIR='''//trim(root)//'/cache'' fpm cache ' &
            //command)
        output = out
    end function fpm_cache

    integer function stat(label) result(n)
        character(len=*), intent(in) :: label
        integer :: p, ios, rc

        n = -1
        rc = sh('env '//path_with//' FORTCACHE_DIR='''//trim(root)// &
            '/cache'' fortcache --stats')
        p = index(out, label//' ')
        if (rc /= 0 .or. p == 0) return
        read (out(p + len(label):), *, iostat=ios) n
    end function stat

    integer function sh(command) result(rc)
        character(len=*), intent(in) :: command

        rc = os_run('/bin/sh', [character(len=PATH_LEN) :: '/bin/sh', '-c', &
            'cd '''//trim(project)//''' && '//command], trim(root)//'/out', &
            trim(root)//'/err')
        out = read_file(trim(root)//'/out')
        err = read_file(trim(root)//'/err')
    end function sh

    subroutine expect(condition, label)
        logical, intent(in) :: condition
        character(len=*), intent(in) :: label

        if (condition) then
            print '(a)', 'PASS '//label
        else
            print '(a)', 'FAIL '//label
            print '(a)', '  stdout: '//out
            print '(a)', '  stderr: '//err
            failures = failures + 1
        end if
    end subroutine expect

    subroutine write_file(path, text)
        character(len=*), intent(in) :: path, text
        integer :: unit

        open (newunit=unit, file=path, status='replace', action='write')
        write (unit, '(a)') text
        close (unit)
    end subroutine write_file

    function read_file(path) result(text)
        character(len=*), intent(in) :: path
        character(len=:), allocatable :: text
        integer :: unit, ios, n

        open (newunit=unit, file=path, access='stream', form='unformatted', &
            status='old', action='read', iostat=ios)
        if (ios /= 0) then
            text = ''
            return
        end if
        inquire (unit=unit, size=n)
        allocate (character(len=max(n, 0)) :: text)
        if (n > 0) read (unit, iostat=ios) text
        close (unit)
    end function read_file

    character(len=1) function nl()
        nl = achar(10)
    end function nl

end program test_fpm_cache
