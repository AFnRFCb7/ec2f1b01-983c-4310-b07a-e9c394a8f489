{
    inputs = { } ;
    outputs =
        { self } :
            {
                lib =
                    { input ? x : x , output ? x : x } :
                        let
                            check =
                                system : runNixOSTest : { pass } :
                                    runNixOSTest
                                        {
                                            name = "personal-machine" ;
                                            nodes.client = { ... } : { } ;
                                            testScript =
                                                if pass then
                                                    ''
                                                        client.wait_for_unit("multi-user.target")
                                                    ''
                                                else
                                                    ''
                                                        assert False, "Intentional test failure"
                                                    '' ;
                                        } ;
                            implementation =
                                { lib , pkgs , ... } @module :
                                    let
                                        identified = input module ;
                                        in
                                            with identified ;
                                                {
                                                    options.git-utilities =
                                                        {
                                                            baseline =
                                                                lib.mkOption
                                                                    {
                                                                        default =
                                                                            { remote , scratch , target } :
                                                                                pkgs.writeShellApplication
                                                                                    {
                                                                                        name = "baseline" ;
                                                                                        runtimeInputs = [ pkgs.git pkgs.libuuid ] ;
                                                                                        text =
                                                                                            ''
                                                                                                STATUS="$( git status --porcelain )" || exit 9
                                                                                                if [[ -n "$STATUS" ]]
                                                                                                then
                                                                                                    echo "Working tree is not clean; aborting." >&2
                                                                                                    exit 1
                                                                                                fi
                                                                                                if ! git fetch "${ remote }" "+${ target }:refs/remotes/${ remote }/${ target }" > /dev/null 2>&1
                                                                                                then
                                                                                                    git switch --orphan "${ target }"
                                                                                                    git commit --m "" --allow-empty --allow-empty-message
                                                                                                    git push "${ remote }" "${ target }"
                                                                                                fi
                                                                                                UUID="$( uuidgen )"
                                                                                                git switch --create "${ scratch }$UUID" "${ remote }/${ target }"
                                                                                            '' ;
                                                                                    } ;
                                                                        type = lib.types.functionTo lib.types.package ;
                                                                    } ;
                                                            post-commit =
                                                                lib.mkOption
                                                                    {
                                                                        default =
                                                                            { remote , sleep } :
                                                                                pkgs.writeShellApplication
                                                                                    {
                                                                                        name = "post-commit" ;
                                                                                        runtimeInputs = [ pkgs.coreutils pkgs.git ] ;
                                                                                        text =
                                                                                            ''
                                                                                                while ! git push "${ remote }" HEAD
                                                                                                do
                                                                                                    sleep "${ builtins.toString sleep }"
                                                                                                done
                                                                                            '' ;
                                                                                    } ;
                                                                        type = lib.types.functionTo lib.types.package ;
                                                                    } ;
                                                            preparation =
                                                                lib.mkOption
                                                                    {
                                                                        default =
                                                                            { preparation , remote , scratch , target } :
                                                                                pkgs.writeShellApplication
                                                                                    {
                                                                                        name = "preparation" ;
                                                                                        runtimeInputs = [ pkgs.git pkgs.libuuid ] ;
                                                                                        text =
                                                                                            ''
                                                                                                STATUS="$( git status --porcelain )" || exit 9
                                                                                                if [[ -n "$STATUS" ]]
                                                                                                then
                                                                                                    echo "Working tree is not clean; aborting." >&2
                                                                                                    exit 1
                                                                                                fi
                                                                                                UUID="$( uuidgen )"
                                                                                                git switch --create "${ preparation }$UUID"
                                                                                                git fetch "${ remote }" "+${ target }:refs/remotes/${ remote }/${ target }"
                                                                                                git rebase -i "${ remote }/${ target }"
                                                                                                git push "${ remote }" HEAD:"${ preparation }$UUID"
                                                                                            '' ;
                                                                                    } ;
                                                                        type = lib.types.functionTo lib.types.package ;
                                                                    } ;
                                                            scratch =
                                                                lib.mkOption
                                                                    {
                                                                        default =
                                                                            { remote , target } :
                                                                                pkgs.writeShellApplication
                                                                                    {
                                                                                        name = "scratch" ;
                                                                                        runtimeInputs = [ pkgs.git ] ;
                                                                                        text =
                                                                                            ''
                                                                                                UNTRACKED="$( git ls-files --others --exclude-standard )" || exit 9
                                                                                                if [[ -n "$UNTRACKED" ]]
                                                                                                then
                                                                                                    echo "Working tree is not clean; aborting." >&2
                                                                                                    exit 1
                                                                                                fi
                                                                                                git commit -a --verbose
                                                                                                git fetch "${ remote }" "${ target }"
                                                                                                git rebase "${ remote }/${ target }"
                                                                                            '' ;
                                                                                    } ;
                                                                        type = lib.types.functionTo
                                                                        lib.types.package ;
                                                                    } ;
                                                        } ;
                                                } ;
                            in
                                {
                                    check = check ;
                                    checks = system : runNixOSTest : { easy = check system runNixOSTest { pass = true ; } ; } ;
                                    implementation = implementation ;
                                } ;
            } ;
}